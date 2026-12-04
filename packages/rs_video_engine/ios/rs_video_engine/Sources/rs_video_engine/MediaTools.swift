import AVFoundation
import ImageIO
import UIKit

/* *****************************************
 *
 * Reading, cutting and converting single videos and photos.
 *
 * Every clip is written upright, at 30 frames a second, in normal (not
 * HDR) colour, and no bigger than 4K on its long side. That makes clips
 * from any source behave the same when a movie is rendered.
 *
 */
enum MediaTools {
  /// The longest side a clip may have, in pixels.
  static let maxSide: CGFloat = 3840

  /// Clips and movies run at 30 frames a second.
  static let frameDuration = CMTime(value: 1, timescale: 30)

  ///
  /// The video's length, its upright size and whether it has sound, as the
  /// map the Dart side reads.
  ///
  static func inspect(_ url: URL) async throws -> [String: Any] {
    let asset = AVURLAsset(url: url)
    let duration = try await asset.load(.duration)
    guard let video = try await asset.loadTracks(withMediaType: .video).first else {
      throw EngineError.noVideoTrack
    }
    let size = try await uprightSize(video)
    let audio = try await asset.loadTracks(withMediaType: .audio)
    return [
      "durationMs": Int((duration.seconds * 1000).rounded()),
      "width": Int(size.width.rounded()),
      "height": Int(size.height.rounded()),
      "hasAudio": !audio.isEmpty,
    ]
  }

  ///
  /// Writes [count] small frames spread evenly over the video into [dir]
  /// and returns their paths, in order.
  ///
  static func filmstrip(_ url: URL, count: Int, dir: URL) async throws -> [String] {
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let asset = AVURLAsset(url: url)
    let duration = try await asset.load(.duration)
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: 240, height: 240)
    // Nearby frames are fine for a strip and much faster to find.
    let tolerance = CMTime(seconds: max(duration.seconds / Double(count * 2), 0.05),
                           preferredTimescale: 600)
    generator.requestedTimeToleranceBefore = tolerance
    generator.requestedTimeToleranceAfter = tolerance
    var paths: [String] = []
    for i in 0..<max(count, 1) {
      let seconds = duration.seconds * (Double(i) + 0.5) / Double(max(count, 1))
      let time = CMTime(seconds: seconds, preferredTimescale: 600)
      let target = dir.appendingPathComponent("frame-\(i).jpg")
      if let frame = try? await generator.image(at: time),
        let data = UIImage(cgImage: frame.image).jpegData(compressionQuality: 0.7)
      {
        try data.write(to: target)
        paths.append(target.path)
      }
    }
    return paths
  }

  ///
  /// Cuts [lengthMs] from [source] starting at [startMs] into a new file at
  /// [dest]: upright, 30 frames a second, normal colour, at most 4K. Writes
  /// a thumbnail to [thumbnail] and returns the new clip's details.
  ///
  static func cutVideo(
    source: URL, startMs: Int, lengthMs: Int, dest: URL, thumbnail: URL
  ) async throws -> [String: Any] {
    let asset = AVURLAsset(url: source)
    let duration = try await asset.load(.duration)
    guard let video = try await asset.loadTracks(withMediaType: .video).first else {
      throw EngineError.noVideoTrack
    }
    let start = CMTime(value: CMTimeValue(startMs), timescale: 1000)
    let wanted = CMTime(value: CMTimeValue(lengthMs), timescale: 1000)
    let left = CMTimeSubtract(duration, start)
    let range = CMTimeRange(start: start, duration: CMTimeMinimum(wanted, left))

    let natural = try await video.load(.naturalSize)
    let transform = try await video.load(.preferredTransform)
    let upright = natural.applying(transform).absolute
    let scale = min(1, maxSide / max(upright.width, upright.height))
    let renderSize = CGSize(
      width: even(upright.width * scale), height: even(upright.height * scale))

    let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: video)
    layer.setTransform(
      uprightTransform(transform, natural: natural)
        .concatenating(CGAffineTransform(scaleX: scale, y: scale)),
      at: .zero)
    let instruction = AVMutableVideoCompositionInstruction()
    instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
    instruction.layerInstructions = [layer]
    let composition = AVMutableVideoComposition()
    composition.renderSize = renderSize
    composition.frameDuration = frameDuration
    composition.instructions = [instruction]
    useStandardColour(composition)

    try await export(
      asset, to: dest, range: range, videoComposition: composition,
      preset: preset(for: asset, big: max(renderSize.width, renderSize.height) > 1920))
    try await writeThumbnail(of: dest, to: thumbnail)
    return try await inspect(dest)
  }

  ///
  /// Turns the photo at [source] into a silent clip of [lengthMs] at [dest],
  /// turned upright and at most 4K, and writes a thumbnail to [thumbnail].
  ///
  static func photoToClip(
    source: URL, lengthMs: Int, dest: URL, thumbnail: URL
  ) async throws -> [String: Any] {
    guard let photo = UIImage(contentsOfFile: source.path) else {
      throw EngineError.unreadable(source.lastPathComponent)
    }
    let scale = min(1, maxSide / max(photo.size.width * photo.scale, photo.size.height * photo.scale))
    let size = CGSize(
      width: even(photo.size.width * photo.scale * scale),
      height: even(photo.size.height * photo.scale * scale))
    // Drawing through UIImage applies the photo's orientation.
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let upright = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      photo.draw(in: CGRect(origin: .zero, size: size))
    }
    guard let image = upright.cgImage else {
      throw EngineError.unreadable(source.lastPathComponent)
    }
    try await writeStill(image, size: size, lengthMs: lengthMs, to: dest)
    let small = UIGraphicsImageRenderer(
      size: fit(size, inside: 600), format: format
    ).image { context in
      upright.draw(in: context.format.bounds)
    }
    try small.jpegData(compressionQuality: 0.8)?.write(to: thumbnail)
    return try await inspect(dest)
  }

  ///
  /// When the video was recorded, from its own metadata. Nil when it
  /// doesn't say.
  ///
  static func videoDate(_ url: URL) async -> Date? {
    let asset = AVURLAsset(url: url)
    if let item = try? await asset.load(.creationDate),
      let date = try? await item.load(.dateValue)
    {
      return date
    }
    return nil
  }

  ///
  /// When the photo was taken, from its EXIF data, read as the phone's local
  /// time. Nil when it doesn't say.
  ///
  static func photoDate(_ url: URL) -> Date? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
      let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String
    else { return nil }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
    return formatter.date(from: text)
  }

  ///
  /// The size of [track]'s picture once turned upright.
  ///
  static func uprightSize(_ track: AVAssetTrack) async throws -> CGSize {
    let natural = try await track.load(.naturalSize)
    let transform = try await track.load(.preferredTransform)
    return natural.applying(transform).absolute
  }

  ///
  /// [transform] with its offset corrected so the turned picture starts at
  /// the top-left corner. Some files carry a rotation without the matching
  /// offset, which would push the picture out of the frame.
  ///
  static func uprightTransform(_ transform: CGAffineTransform, natural: CGSize)
    -> CGAffineTransform
  {
    let box = CGRect(origin: .zero, size: natural).applying(transform)
    return transform.concatenating(
      CGAffineTransform(translationX: -box.minX, y: -box.minY))
  }

  ///
  /// Asks the encoder for standard (Rec. 709) colour, which turns HDR video
  /// into normal colour.
  ///
  static func useStandardColour(_ composition: AVMutableVideoComposition) {
    composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
    composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
    composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
  }

  ///
  /// The export preset: HEVC for pictures bigger than 1080p, which keeps 4K
  /// files small, and H.264 otherwise, which plays everywhere. Falls back to
  /// H.264 when the phone can't write HEVC.
  ///
  static func preset(for asset: AVAsset, big: Bool) async -> String {
    if big {
      let presets = await withCheckedContinuation { continuation in
        AVAssetExportSession.determineCompatibility(
          ofExportPreset: AVAssetExportPresetHEVCHighestQuality,
          with: asset, outputFileType: .mov
        ) { continuation.resume(returning: $0) }
      }
      if presets { return AVAssetExportPresetHEVCHighestQuality }
    }
    return AVAssetExportPresetHighestQuality
  }

  ///
  /// Exports [asset] to [dest] as a .mov, replacing any file there.
  /// [session] receives the export session, so its progress can be read and
  /// it can be stopped.
  ///
  static func export(
    _ asset: AVAsset,
    to dest: URL,
    range: CMTimeRange? = nil,
    videoComposition: AVVideoComposition?,
    preset: String,
    session onSession: ((AVAssetExportSession) -> Void)? = nil
  ) async throws {
    try? FileManager.default.removeItem(at: dest)
    guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
      throw EngineError.exportFailed("no session for \(preset)")
    }
    session.outputURL = dest
    session.outputFileType = .mov
    session.shouldOptimizeForNetworkUse = true
    session.videoComposition = videoComposition
    if let range { session.timeRange = range }
    onSession?(session)
    await withCheckedContinuation { continuation in
      session.exportAsynchronously { continuation.resume() }
    }
    switch session.status {
    case .completed:
      return
    case .cancelled:
      try? FileManager.default.removeItem(at: dest)
      throw EngineError.cancelled
    default:
      try? FileManager.default.removeItem(at: dest)
      throw EngineError.exportFailed(session.error?.localizedDescription ?? "unknown")
    }
  }

  ///
  /// Saves a picture from the start of the video at [url] as a JPEG at
  /// [target], no bigger than 600 pixels on its long side.
  ///
  static func writeThumbnail(of url: URL, to target: URL) async throws {
    let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: 600, height: 600)
    let (image, _) = try await generator.image(at: .zero)
    try UIImage(cgImage: image).jpegData(compressionQuality: 0.8)?.write(to: target)
  }

  ///
  /// Writes a silent video of [lengthMs] that shows [image] the whole time.
  /// Two frames are enough: one at the start and one just before the end.
  ///
  private static func writeStill(
    _ image: CGImage, size: CGSize, lengthMs: Int, to dest: URL
  ) async throws {
    try? FileManager.default.removeItem(at: dest)
    let writer = try AVAssetWriter(outputURL: dest, fileType: .mov)
    let big = max(size.width, size.height) > 1920
    let input = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: big ? AVVideoCodecType.hevc : AVVideoCodecType.h264,
        AVVideoWidthKey: Int(size.width),
        AVVideoHeightKey: Int(size.height),
        AVVideoColorPropertiesKey: [
          AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
          AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
          AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
      ])
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: Int(size.width),
        kCVPixelBufferHeightKey as String: Int(size.height),
      ])
    writer.add(input)
    guard writer.startWriting() else {
      throw EngineError.exportFailed(writer.error?.localizedDescription ?? "writer")
    }
    writer.startSession(atSourceTime: .zero)
    guard let buffer = pixelBuffer(image, size: size, pool: adaptor.pixelBufferPool) else {
      throw EngineError.exportFailed("pixel buffer")
    }
    let length = CMTime(value: CMTimeValue(lengthMs), timescale: 1000)
    for time in [CMTime.zero, CMTimeSubtract(length, frameDuration)] {
      while !input.isReadyForMoreMediaData {
        try await Task.sleep(nanoseconds: 5_000_000)
      }
      adaptor.append(buffer, withPresentationTime: time)
    }
    input.markAsFinished()
    writer.endSession(atSourceTime: length)
    await writer.finishWriting()
    if writer.status != .completed {
      throw EngineError.exportFailed(writer.error?.localizedDescription ?? "writer")
    }
  }

  ///
  /// A pixel buffer of [size] with [image] drawn into it, for the writer.
  ///
  private static func pixelBuffer(_ image: CGImage, size: CGSize, pool: CVPixelBufferPool?)
    -> CVPixelBuffer?
  {
    var buffer: CVPixelBuffer?
    if let pool {
      CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
    } else {
      CVPixelBufferCreate(
        nil, Int(size.width), Int(size.height), kCVPixelFormatType_32BGRA,
        [kCVPixelBufferCGImageCompatibilityKey: true,
         kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary,
        &buffer)
    }
    guard let buffer else { return nil }
    CVPixelBufferLockBaseAddress(buffer, [])
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    guard
      let context = CGContext(
        data: CVPixelBufferGetBaseAddress(buffer),
        width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
        bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
          | CGBitmapInfo.byteOrder32Little.rawValue)
    else { return nil }
    context.draw(image, in: CGRect(origin: .zero, size: size))
    return buffer
  }

  ///
  /// [value] rounded down to an even number of pixels, at least 2, which
  /// every video encoder accepts.
  ///
  static func even(_ value: CGFloat) -> CGFloat {
    max(2, (value / 2).rounded(.down) * 2)
  }

  ///
  /// [size] scaled down, if needed, so its long side is at most [side].
  ///
  static func fit(_ size: CGSize, inside side: CGFloat) -> CGSize {
    let scale = min(1, side / max(size.width, size.height))
    return CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
  }
}

/* *****************************************
 *
 * A size with both sides made positive, as a rotation can flip their sign.
 *
 */
extension CGSize {
  var absolute: CGSize { CGSize(width: abs(width), height: abs(height)) }
}
