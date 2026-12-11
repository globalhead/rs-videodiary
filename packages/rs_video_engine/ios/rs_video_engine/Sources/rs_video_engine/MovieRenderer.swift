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

  /// How fast the movie plays: 1 is normal, 2 twice as fast.
  let speed: Double

  /// The drum hit laid every [beatEvery] seconds of the finished movie,
  /// or nil for no beat.
  let beat: URL?
  let beatEvery: Double

  ///
  /// Reads the job from the call's arguments, with the beat's sound file
  /// at [beat] when the job asks for one.
  ///
  init(_ args: [String: Any], beat: URL? = nil) {
    clips = (args["clips"] as? [[String: Any]] ?? []).map(RenderClip.init)
    size = CGSize(width: args.int("width"), height: args.int("height"))
    output = URL(fileURLWithPath: args.string("outputPath"))
    speed = max(1, (args["speed"] as? NSNumber)?.doubleValue ?? 1)
    beatEvery = (args["beatEvery"] as? NSNumber)?.doubleValue ?? 0
    self.beat = beatEvery > 0 ? beat : nil
  }
}

/* *****************************************
 *
 * Renders a movie: lays the clips end to end, fits each whole into the
 * 16:9 frame with black bars, keeps each clip's sound unless it's turned
 * off, and shows each clip's date-and-caption picture while that clip
 * plays.
 *
 * One render runs at a time. Its progress can be read and it can be
 * stopped from any thread.
 *
 */
final class MovieRenderer: @unchecked Sendable {
  private let lock = NSLock()
  private var session: AVAssetExportSession?
  private var stopped = false

  /// How far the running render is, from 0 to 1.
  var progress: Float {
    lock.lock()
    defer { lock.unlock() }
    return session?.progress ?? 0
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
    lock.unlock()

    let composition = AVMutableComposition()
    guard
      let videoTrack = composition.addMutableTrack(
        withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { throw EngineError.exportFailed("no video track") }
    let audioTrack = composition.addMutableTrack(
      withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
    let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
    // Each caption's picture and when it shows. The layers are made from
    // these on the main thread, once the clips are laid out.
    var overlays: [Overlay] = []
    var cursor = CMTime.zero
    // Where a moment of the clips lands in the finished movie once it's
    // sped up. The composition is laid out at normal speed and squeezed
    // at the end; the picture's position and the captions follow the
    // squeezed times.
    let speed = job.speed
    func played(_ time: CMTime) -> CMTime {
      speed == 1 ? time : CMTimeMultiplyByFloat64(time, multiplier: 1 / speed)
    }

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
      layer.setTransform(try await fitTransform(source, into: job.size), at: played(cursor))
      if let overlay = clip.overlay,
        let image = Self.rgbaImage(
          overlay, width: Int(clip.overlayRect.width), height: Int(clip.overlayRect.height))
      {
        overlays.append(
          Overlay(
            image: image, rect: clip.overlayRect, start: played(cursor),
            duration: CMTimeSubtract(played(CMTimeAdd(cursor, duration)), played(cursor))))
      }
      cursor = CMTimeAdd(cursor, duration)
    }
    // A movie made only of silent or muted clips gets no sound track at all; an
    // empty one can make the export fail.
    if let audioTrack, audioTrack.segments.isEmpty {
      composition.removeTrack(audioTrack)
    }
    if speed != 1 {
      composition.scaleTimeRange(
        CMTimeRange(start: .zero, duration: cursor), toDuration: played(cursor))
      cursor = played(cursor)
    }
    // Where the picture really ends. Squeezing can round it a tick away
    // from the sum above; a beat running past the picture, or the picture
    // past the instruction, makes the export fail.
    if videoTrack.timeRange.duration > .zero {
      cursor = videoTrack.timeRange.end
    }

    if let beat = job.beat {
      try await addBeat(beat, every: job.beatEvery, to: composition, length: cursor)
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
      // Core Animation layers made on a background thread leave a
      // transaction open there that can lock up the main thread once the
      // render is done, so the app froze and was ended. They're made on
      // the main thread, in a transaction of their own.
      let size = job.size
      let pending = overlays
      video.animationTool = await MainActor.run {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let frame = CGRect(origin: .zero, size: size)
        let parent = CALayer()
        parent.frame = frame
        let videoLayer = CALayer()
        videoLayer.frame = frame
        parent.addSublayer(videoLayer)
        for overlay in pending {
          parent.addSublayer(Self.overlayLayer(overlay, frame: size))
        }
        return AVVideoCompositionCoreAnimationTool(
          postProcessingAsVideoLayer: videoLayer, in: parent)
      }
    }

    try checkStopped()
    let preset = await MediaTools.preset(for: composition, big: job.size.width > 1920)
    try await MediaTools.export(
      composition, to: job.output, videoComposition: video, preset: preset
    ) { session in
      self.lock.lock()
      self.session = session
      let stopNow = self.stopped
      self.lock.unlock()
      if stopNow { session.cancelExport() }
    }
    lock.lock()
    session = nil
    lock.unlock()
  }

  ///
  /// Lays the drum hit at [url] into a sound track of its own, every
  /// [every] seconds from the start until [length]. Added after the
  /// movie is sped up, so the beat keeps its own time. A hit is cut short
  /// where the next one or the movie's end comes first.
  ///
  private func addBeat(
    _ url: URL, every: Double, to composition: AVMutableComposition, length: CMTime
  ) async throws {
    guard every > 0,
      let hit = try await AVURLAsset(url: url).loadTracks(withMediaType: .audio).first,
      let track = composition.addMutableTrack(
        withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { return }
    let hitRange = try await hit.load(.timeRange)
    let step = CMTime(seconds: every, preferredTimescale: 600)
    var at = CMTime.zero
    while at < length {
      // Silence up to this hit, so each lands at its own time.
      let end = track.timeRange.end
      if at > end {
        track.insertEmptyTimeRange(CMTimeRange(start: end, end: at))
      }
      let room = CMTimeMinimum(step, CMTimeSubtract(length, at))
      // A sliver at the very end isn't heard, and is left out.
      if room.seconds < 0.02 { break }
      let piece = CMTimeRange(
        start: hitRange.start, duration: CMTimeMinimum(hitRange.duration, room))
      try track.insertTimeRange(piece, of: hit, at: at)
      at = CMTimeAdd(at, step)
    }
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
  /// A clip's caption picture, where in the frame it goes, and when it
  /// shows in the finished movie.
  ///
  private struct Overlay: @unchecked Sendable {
    let image: CGImage
    let rect: CGRect
    let start: CMTime
    let duration: CMTime
  }

  ///
  /// A layer showing [overlay]'s picture at its rect, visible only while
  /// its clip plays. Core Animation measures from the frame's bottom edge
  /// here, so the rect is flipped. Made on the main thread.
  ///
  @MainActor
  private static func overlayLayer(_ overlay: Overlay, frame: CGSize) -> CALayer {
    let rect = overlay.rect
    let start = overlay.start
    let duration = overlay.duration
    let layer = CALayer()
    layer.contents = overlay.image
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
