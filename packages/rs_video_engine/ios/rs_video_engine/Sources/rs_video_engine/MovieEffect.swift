import AVFoundation
import CoreImage

/* *****************************************
 *
 * A look laid over a whole rendered movie, frame by frame. Each frame's
 * randomness comes from its number, so the same movie always renders the
 * same way.
 *
 * Flicker: the light dips and lifts a little from frame to frame, like a
 * projector lamp. Old projector: sepia, a stronger flicker, film grain,
 * now and then a thin scratch, dark corners and a slight up-and-down
 * wobble of the film in the gate.
 *
 */
enum MovieEffect: String {
  case flicker
  case oldProjector

  ///
  /// Writes [source] to [dest] with the effect over every frame, keeping
  /// the sound. [onSession] gets the export, for progress and stopping.
  ///
  func apply(
    from source: URL, to dest: URL, preset: String,
    session onSession: ((AVAssetExportSession) -> Void)? = nil
  ) async throws {
    let asset = AVURLAsset(url: source)
    let composition = try await AVMutableVideoComposition.videoComposition(
      with: asset
    ) { request in
      let frame = Int((request.compositionTime.seconds * 30).rounded())
      let image = self.frame(request.sourceImage, number: frame)
      request.finish(with: image.cropped(to: request.sourceImage.extent), context: nil)
    }
    composition.frameDuration = MediaTools.frameDuration
    composition.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
    MediaTools.useStandardColour(composition)
    try await MediaTools.export(
      asset, to: dest, videoComposition: composition, preset: preset, session: onSession)
  }

  ///
  /// [image], frame [number] of the movie, with the effect.
  ///
  func frame(_ image: CIImage, number: Int) -> CIImage {
    let extent = image.extent
    switch self {
    case .flicker:
      // Mostly small dips, now and then a brighter flash.
      let shift = 0.06 * (Self.noise(number, 1) - 0.5) * 2
        + (Self.noise(number, 2) > 0.93 ? 0.05 : 0)
      return image.applyingFilter("CIColorControls", parameters: [
        kCIInputBrightnessKey: shift
      ])
    case .oldProjector:
      // The film wobbles a little in the gate.
      let weave = (Self.noise(number / 2, 3) - 0.5) * 0.006 * extent.height
      var out = image.transformed(by: CGAffineTransform(translationX: 0, y: weave))
        .composited(over: CIImage(color: .black).cropped(to: extent))
        .cropped(to: extent)
      out = out.applyingFilter("CISepiaTone", parameters: [kCIInputIntensityKey: 0.85])
      out = out.applyingFilter("CIColorControls", parameters: [
        kCIInputBrightnessKey: 0.1 * (Self.noise(number, 4) - 0.5),
        kCIInputContrastKey: 1.1,
        kCIInputSaturationKey: 0.8,
      ])
      // Grain: random grey specks, moved every frame.
      let grain = CIFilter(name: "CIRandomGenerator")?.outputImage?
        .transformed(by: CGAffineTransform(
          translationX: CGFloat(Self.noise(number, 5) * 500),
          y: CGFloat(Self.noise(number, 6) * 500)))
        .applyingFilter("CIColorMatrix", parameters: [
          "inputRVector": CIVector(x: 1, y: 0, z: 0, w: 0),
          "inputGVector": CIVector(x: 1, y: 0, z: 0, w: 0),
          "inputBVector": CIVector(x: 1, y: 0, z: 0, w: 0),
          "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
          "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0.09),
        ])
        .cropped(to: extent)
      if let grain { out = grain.composited(over: out) }
      // Now and then one or two thin light scratches down the film.
      for line in 0..<2 where Self.noise(number / 3, 10 + line) > 0.6 {
        let x = extent.minX + CGFloat(Self.noise(number / 3, 20 + line)) * extent.width
        let width = max(1, extent.width / 960)
        let scratch = CIImage(color: CIColor(red: 1, green: 0.97, blue: 0.9, alpha: 0.35))
          .cropped(to: CGRect(x: x, y: extent.minY, width: width, height: extent.height))
        out = scratch.composited(over: out)
      }
      // Dark corners, as from an old lens.
      out = out.applyingFilter("CIVignette", parameters: [
        kCIInputIntensityKey: 1.1,
        kCIInputRadiusKey: 1.6,
      ])
      return out.cropped(to: extent)
    }
  }

  ///
  /// A number from 0 to 1 that looks random but is always the same for
  /// [frame] and [salt].
  ///
  static func noise(_ frame: Int, _ salt: Int) -> Double {
    var x = UInt64(bitPattern: Int64(frame &* 73_856_093 ^ salt &* 19_349_663))
    x ^= x >> 33
    x = x &* 0xff51_afd7_ed55_8ccd
    x ^= x >> 33
    x = x &* 0xc4ce_b9fe_1a85_ec53
    x ^= x >> 33
    return Double(x % 10_000) / 10_000
  }
}
