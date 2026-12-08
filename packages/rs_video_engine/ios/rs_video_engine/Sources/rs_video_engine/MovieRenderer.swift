import AVFoundation
import QuartzCore
import UIKit

/* *****************************************
 *
 * One clip of a movie to render, as the Dart side sends it: the clip's
 * file, whether its sound is kept, and optionally a picture of its date
 * and caption with where it goes, in whole pixels from the frame's
 * top-left corner. The picture is raw 8-bit RGBA, premultiplied, exactly
 * the rect's size.
 *
 */
struct RenderClip {
  let url: URL
  let sound: Bool
  let overlay: URL?
  let overlayRect: CGRect

  ///
  /// Reads one entry of the job's clip list.
  ///
  init(_ map: [String: Any]) {
    url = URL(fileURLWithPath: map.string("path"))
    sound = map["sound"] as? Bool ?? true
    let path = map["overlayPath"] as? String
    overlay = path.map { URL(fileURLWithPath: $0) }
    overlayRect = CGRect(
      x: map.double("overlayX"), y: map.double("overlayY"),
      width: map.double("overlayWidth"), height: map.double("overlayHeight"))
  }
}

/* *****************************************
 *
 * A whole render job: the clips in order, the frame size, and the file to
 * write.
 *
 */
struct RenderJob {
  let clips: [RenderClip]
  let size: CGSize
  let output: URL
  let effect: MovieEffect?

  ///
  /// Reads the job from the call's arguments.
  ///
  init(_ args: [String: Any]) {
    clips = (args["clips"] as? [[String: Any]] ?? []).map(RenderClip.init)
    size = CGSize(width: args.int("width"), height: args.int("height"))
    output = URL(fileURLWithPath: args.string("outputPath"))
    effect = (args["effect"] as? String).flatMap(MovieEffect.init(rawValue:))
  }
}

/* *****************************************
 *
 * Renders a movie: lays the clips end to end, fits each whole into the
 * 16:9 frame with black bars, keeps each clip's sound unless it's turned
 * off, and shows each clip's date-and-caption picture while that clip
 * plays. With an effect, a second pass lays it over the finished movie,
 * captions included, as if the whole film were projected.
 *
 * One render runs at a time. Its progress can be read and it can be
 * stopped from any thread.
 *
 */
final class MovieRenderer: @unchecked Sendable {
  private let lock = NSLock()
  private var session: AVAssetExportSession?
  private var stopped = false

  /// How much of the whole render the passes before the running one
  /// took, and how much the running one takes, from 0 to 1.
  private var passStart: Float = 0
  private var passShare: Float = 1

  /// How far the running render is, from 0 to 1.
  var progress: Float {
    lock.lock()
    defer { lock.unlock() }
    return passStart + (session?.progress ?? 0) * passShare
  }

  ///
  /// Stops the running render, if any. The render then throws
  /// EngineError.cancelled.
  ///
  func cancel() {
    lock.lock()
    stopped = true
    let running = session
    lock.unlock()
    running?.cancelExport()
  }

  ///
  /// Renders [job] into its output file.
  ///
  func render(_ job: RenderJob) async throws {
    lock.lock()
    stopped = false
    session = nil
    passStart = 0
    passShare = job.effect == nil ? 1 : 0.5
    lock.unlock()

    let composition = AVMutableComposition()
    guard
      let videoTrack = composition.addMutableTrack(
        withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { throw EngineError.exportFailed("no video track") }
    let audioTrack = composition.addMutableTrack(
      withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
    let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
    var overlays: [CALayer] = []
    var cursor = CMTime.zero

    for clip in job.clips {
      try checkStopped()
      let asset = AVURLAsset(url: clip.url)
      guard let source = try await asset.loadTracks(withMediaType: .video).first else {
        throw EngineError.noVideoTrack
      }
      // The picture's own time range, which can be a little shorter than
      // the file's, so the cut never runs past the last frame.
      let range = try await source.load(.timeRange)
      let duration = range.duration
      try videoTrack.insertTimeRange(range, of: source, at: cursor)
      if clip.sound, let audioTrack,
        let sound = try await asset.loadTracks(withMediaType: .audio).first
      {
        // Only where sound and picture overlap, so the sound stays in step
        // with its clip.
        let both = range.intersection(try await sound.load(.timeRange))
        if both.duration > .zero {
          try? audioTrack.insertTimeRange(
            both, of: sound, at: CMTimeAdd(cursor, CMTimeSubtract(both.start, range.start)))
        }
      }
      layer.setTransform(try await fitTransform(source, into: job.size), at: cursor)
      if let overlay = clip.overlay,
        let picture = overlayLayer(overlay, rect: clip.overlayRect, frame: job.size,
                                   from: cursor, duration: duration)
      {
        overlays.append(picture)
      }
      cursor = CMTimeAdd(cursor, duration)
    }
    // A movie made only of silent or muted clips gets no sound track at all; an
    // empty one can make the export fail.
    if let audioTrack, audioTrack.segments.isEmpty {
      composition.removeTrack(audioTrack)
    }

    let instruction = AVMutableVideoCompositionInstruction()
    instruction.timeRange = CMTimeRange(start: .zero, duration: cursor)
    instruction.backgroundColor = UIColor.black.cgColor
    instruction.layerInstructions = [layer]
    let video = AVMutableVideoComposition()
    video.renderSize = job.size
    video.frameDuration = MediaTools.frameDuration
    video.instructions = [instruction]
    MediaTools.useStandardColour(video)
    if !overlays.isEmpty {
      let frame = CGRect(origin: .zero, size: job.size)
      let parent = CALayer()
      parent.frame = frame
      let videoLayer = CALayer()
      videoLayer.frame = frame
      parent.addSublayer(videoLayer)
      overlays.forEach(parent.addSublayer)
      video.animationTool = AVVideoCompositionCoreAnimationTool(
        postProcessingAsVideoLayer: videoLayer, in: parent)
    }

    try checkStopped()
    let preset = await MediaTools.preset(for: composition, big: job.size.width > 1920)
    // With an effect the plain movie goes to a temporary file first.
    let plain =
      job.effect == nil
      ? job.output
      : job.output.deletingPathExtension().appendingPathExtension("plain.mov")
    try await MediaTools.export(
      composition, to: plain, videoComposition: video, preset: preset, session: watch)
    if let effect = job.effect {
      defer { try? FileManager.default.removeItem(at: plain) }
      lock.lock()
      session = nil
      passStart = 0.5
      lock.unlock()
      try checkStopped()
      try await effect.apply(from: plain, to: job.output, preset: preset, session: watch)
    }
    lock.lock()
    session = nil
    lock.unlock()
  }

  ///
  /// Keeps hold of a running export, for progress and stopping, and stops
  /// it at once if [cancel] came first.
  ///
  private func watch(_ session: AVAssetExportSession) {
    lock.lock()
    self.session = session
    let stopNow = stopped
    lock.unlock()
    if stopNow { session.cancelExport() }
  }

  ///
  /// Throws EngineError.cancelled once [cancel] was called.
  ///
  private func checkStopped() throws {
    lock.lock()
    defer { lock.unlock() }
    if stopped { throw EngineError.cancelled }
  }

  ///
  /// Turns the clip upright, scales it to fit [frame] whole, and centres
  /// it, leaving black bars on the sides or at the top and bottom.
  ///
  private func fitTransform(_ track: AVAssetTrack, into frame: CGSize) async throws
    -> CGAffineTransform
  {
    let natural = try await track.load(.naturalSize)
    let preferred = try await track.load(.preferredTransform)
    let upright = natural.applying(preferred).absolute
    let scale = min(frame.width / upright.width, frame.height / upright.height)
    let dx = (frame.width - upright.width * scale) / 2
    let dy = (frame.height - upright.height * scale) / 2
    return MediaTools.uprightTransform(preferred, natural: natural)
      .concatenating(CGAffineTransform(scaleX: scale, y: scale))
      .concatenating(CGAffineTransform(translationX: dx, y: dy))
  }

  ///
  /// A layer showing the raw pixels at [url] at [rect], visible only while
  /// its clip plays, from [start] for [duration]. Core Animation measures
  /// from the frame's bottom edge here, so the rect is flipped.
  ///
  private func overlayLayer(
    _ url: URL, rect: CGRect, frame: CGSize, from start: CMTime, duration: CMTime
  ) -> CALayer? {
    guard let image = Self.rgbaImage(url, width: Int(rect.width), height: Int(rect.height))
    else { return nil }
    let layer = CALayer()
    layer.contents = image
    layer.contentsGravity = .resize
    layer.frame = CGRect(
      x: rect.minX, y: frame.height - rect.maxY, width: rect.width, height: rect.height)
    layer.opacity = 0
    let show = CABasicAnimation(keyPath: "opacity")
    show.fromValue = 1
    show.toValue = 1
    // A begin time of 0 means "now" to Core Animation; this constant means
    // the start of the movie.
    show.beginTime =
      start == .zero ? AVCoreAnimationBeginTimeAtZero : start.seconds
    show.duration = duration.seconds
    show.isRemovedOnCompletion = false
    show.fillMode = .removed
    layer.add(show, forKey: "show")
    return layer
  }

  ///
  /// An 8-bit sRGB image from the raw premultiplied RGBA pixels at [url],
  /// the one format the overlay compositing reliably shows. Nil when the
  /// file isn't exactly [width] × [height] pixels.
  ///
  static func rgbaImage(_ url: URL, width: Int, height: Int) -> CGImage? {
    guard width > 0, height > 0,
      let data = try? Data(contentsOf: url), data.count == width * height * 4,
      let provider = CGDataProvider(data: data as CFData),
      let space = CGColorSpace(name: CGColorSpace.sRGB)
    else { return nil }
    return CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
      bytesPerRow: width * 4, space: space,
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
      provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
  }
}
