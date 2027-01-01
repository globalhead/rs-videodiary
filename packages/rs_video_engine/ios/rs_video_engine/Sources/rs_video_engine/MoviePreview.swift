import AVFoundation
import Flutter
import UIKit

/* *****************************************
 *
 * Plays the movie before it's rendered, as one video: the same
 * composition the render writes, with the same cuts, speed and beat, so
 * the preview matches the finished movie frame for frame. Only the
 * captions are left out; the app draws them on top.
 *
 * Tells the app over [channel] when a new clip starts ("previewClip", with
 * its index) and when the movie has played to its end ("previewEnded").
 * One preview plays at a time; everything runs on the main thread.
 *
 */
@MainActor
final class MoviePreview {
  static let shared = MoviePreview()

  /// The player every preview view shows.
  let player = AVPlayer()

  /// Where the app hears about clip changes and the end.
  var channel: FlutterMethodChannel?

  /// Where each clip starts in the movie, as played.
  private var starts: [CMTime] = []
  private var boundaries: Any?
  private var ended: NSObjectProtocol?

  /// Counts the loads, so one that finishes after a newer one is dropped.
  private var generation = 0

  ///
  /// Creates the player, which never waits to buffer: the files are on the
  /// phone.
  ///
  private init() {
    player.automaticallyWaitsToMinimizeStalling = false
    player.actionAtItemEnd = .pause
  }

  ///
  /// Lays out [job] as the render does and loads it, paused at [at]
  /// seconds of the movie. Returns where each clip starts and how long the
  /// movie is, in seconds. [beatFile] is where the beat's sound is
  /// written; its folder is made when missing.
  ///
  func open(_ job: RenderJob, at: Double, beatFile: URL) async throws -> [String: Any] {
    generation += 1
    let mine = generation
    try? AVAudioSession.sharedInstance().setCategory(.playback)
    try? FileManager.default.createDirectory(
      at: beatFile.deletingLastPathComponent(), withIntermediateDirectories: true)
    let built = try await MovieRenderer.compose(job, beatFile: beatFile)
    guard mine == generation else { throw EngineError.cancelled }
    let item = AVPlayerItem(asset: built.composition)
    item.videoComposition = built.video
    // Sped-up sound keeps its pitch, as in the render.
    item.audioTimePitchAlgorithm = .spectral
    forget()
    starts = built.starts
    player.replaceCurrentItem(with: item)
    let time = CMTime(seconds: max(0, at), preferredTimescale: 600)
    _ = await player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
    watch(item)
    return [
      "starts": built.starts.map(\.seconds),
      "length": built.length.seconds,
    ]
  }

  ///
  /// Plays from where it is.
  ///
  func play() {
    player.play()
  }

  ///
  /// Pauses where it is.
  ///
  func pause() {
    player.pause()
  }

  ///
  /// Moves to [seconds] of the movie, to the exact frame.
  ///
  func seek(_ seconds: Double) async {
    let time = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
    _ = await player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
  }

  ///
  /// Where it is, in seconds of the movie.
  ///
  var position: Double {
    let time = player.currentTime()
    return time.isNumeric ? time.seconds : 0
  }

  ///
  /// Stops and lets go of the movie.
  ///
  func close() {
    generation += 1
    player.pause()
    forget()
    player.replaceCurrentItem(with: nil)
  }

  ///
  /// Tells the app each time a clip after the first starts, and when the
  /// movie ends.
  ///
  private func watch(_ item: AVPlayerItem) {
    let later = starts.dropFirst().map { NSValue(time: $0) }
    if !later.isEmpty {
      boundaries = player.addBoundaryTimeObserver(forTimes: later, queue: .main) {
        [weak self] in
        MainActor.assumeIsolated { self?.tellClip() }
      }
    }
    ended = NotificationCenter.default.addObserver(
      forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { _ = self?.channel?.invokeMethod("previewEnded", arguments: nil) }
    }
  }

  ///
  /// Tells the app which clip is playing now.
  ///
  private func tellClip() {
    let now = player.currentTime()
    let index = max(0, (starts.lastIndex { CMTimeCompare($0, now) <= 0 } ?? 0))
    channel?.invokeMethod("previewClip", arguments: index)
  }

  ///
  /// Removes the observers of the last movie.
  ///
  private func forget() {
    if let boundaries { player.removeTimeObserver(boundaries) }
    boundaries = nil
    if let ended { NotificationCenter.default.removeObserver(ended) }
    ended = nil
  }
}

/* *****************************************
 *
 * Makes the views that show the preview's player, for the app's
 * "rs_video_engine/preview" platform view.
 *
 */
final class PreviewViewFactory: NSObject, FlutterPlatformViewFactory {
  ///
  /// Makes one view showing the preview.
  ///
  func create(
    withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
  ) -> FlutterPlatformView {
    MainActor.assumeIsolated { PreviewPlatformView(frame: frame) }
  }
}

/* *****************************************
 *
 * One view showing the preview's player, the whole movie fitted in it.
 *
 */
final class PreviewPlatformView: NSObject, FlutterPlatformView, @unchecked Sendable {
  private let shown: PlayerView

  ///
  /// Creates the view at [frame].
  ///
  @MainActor
  init(frame: CGRect) {
    shown = PlayerView(frame: frame)
    shown.backgroundColor = .black
    shown.playerLayer.videoGravity = .resizeAspect
    shown.playerLayer.player = MoviePreview.shared.player
    super.init()
  }

  ///
  /// The view Flutter places.
  ///
  func view() -> UIView { shown }
}

/* *****************************************
 *
 * A view whose own layer plays video, so it always fills the view.
 *
 */
final class PlayerView: UIView {
  ///
  /// Makes the view's layer a player layer.
  ///
  override class var layerClass: AnyClass { AVPlayerLayer.self }

  /// The view's layer, as the player layer it is.
  var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}
