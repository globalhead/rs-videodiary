import Flutter
import UIKit

/* *****************************************
 *
 * The plugin's front door: takes the app's calls on the "rs_video_engine"
 * channel and hands each to the class that does the work. Every answer goes
 * back on the main thread, as Flutter requires.
 *
 */
public class RsVideoEnginePlugin: NSObject, FlutterPlugin {
  private let picker = LibraryPicker()
  private let camera = CameraRecorder()
  private let renderer = MovieRenderer()

  /// Finds the app's bundled files, such as sounds, by their Flutter name.
  private let registrar: FlutterPluginRegistrar

  ///
  /// Creates the plugin for [registrar].
  ///
  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
  }

  ///
  /// Registers the plugin on its channel when the app starts.
  ///
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "rs_video_engine", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RsVideoEnginePlugin(registrar: registrar), channel: channel)
    registrar.register(PreviewViewFactory(), withId: "rs_video_engine/preview")
    MainActor.assumeIsolated { MoviePreview.shared.channel = channel }
  }

  ///
  /// Runs the asked-for method and answers with its result, or with a
  /// FlutterError whose code says what went wrong.
  ///
  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let reply = Reply(result)
    switch call.method {
    case "pickFromLibrary":
      Task { @MainActor in
        let items = await picker.pick(tempDir: args.string("tempDir"))
        reply.send(items)
      }
    case "photosAccess":
      result(PhotosBrowser.access())
    case "requestPhotosAccess":
      reply.run { await PhotosBrowser.requestAccess() }
    case "listOriginals":
      reply.run { PhotosBrowser.list(albumId: args["albumId"] as? String) }
    case "listAlbums":
      reply.run { PhotosBrowser.albums() }
    case "thumbnail":
      reply.run { await PhotosBrowser.thumbnail(id: args.string("id"), size: args.int("size")) }
    case "copyOriginals":
      reply.run {
        await PhotosBrowser.copy(
          ids: args["ids"] as? [String] ?? [], tempDir: args.string("tempDir"))
      }
    case "choosePhotos":
      Task { @MainActor in
        await PhotosBrowser.chooseMore()
        reply.send(nil)
      }
    case "openSettings":
      Task { @MainActor in
        PhotosBrowser.openSettings()
        reply.send(nil)
      }
    case "record":
      Task { @MainActor in
        reply.send(await camera.record(tempDir: args.string("tempDir")))
      }
    case "inspect":
      reply.run { try await MediaTools.inspect(URL(fileURLWithPath: args.string("path"))) }
    case "filmstrip":
      reply.run {
        try await MediaTools.filmstrip(
          URL(fileURLWithPath: args.string("path")),
          count: args.int("count"),
          dir: URL(fileURLWithPath: args.string("dir")))
      }
    case "cutVideo":
      reply.run {
        try await MediaTools.cutVideo(
          source: URL(fileURLWithPath: args.string("source")),
          startMs: args.int("startMs"),
          lengthMs: args.int("lengthMs"),
          dest: URL(fileURLWithPath: args.string("dest")),
          thumbnail: URL(fileURLWithPath: args.string("thumbnail")))
      }
    case "photoToClip":
      reply.run {
        try await MediaTools.photoToClip(
          source: URL(fileURLWithPath: args.string("source")),
          lengthMs: args.int("lengthMs"),
          dest: URL(fileURLWithPath: args.string("dest")),
          thumbnail: URL(fileURLWithPath: args.string("thumbnail")))
      }
    case "adjustClip":
      reply.run {
        try await MediaTools.adjust(
          source: URL(fileURLWithPath: args.string("source")),
          dest: URL(fileURLWithPath: args.string("dest")),
          thumbnail: URL(fileURLWithPath: args.string("thumbnail")),
          quarterTurns: args.int("quarterTurns"),
          flipped: args.bool("flipped"),
          tone: Tone(
            shift: args.double("colourShift"),
            brilliance: (args["brilliance"] as? NSNumber)?.doubleValue ?? 0,
            contrast: (args["contrast"] as? NSNumber)?.doubleValue ?? 0,
            saturation: (args["saturation"] as? NSNumber)?.doubleValue ?? 0,
            vibrance: (args["vibrance"] as? NSNumber)?.doubleValue ?? 0,
            vignette: (args["vignette"] as? NSNumber)?.doubleValue ?? 0),
          volume: Float(args.double("volume")),
          crop: (args["crop"] as? [Double]).flatMap { box in
            box.count == 4 ? CGRect(x: box[0], y: box[1], width: box[2], height: box[3]) : nil
          },
          effect: PhotoEffect(rawValue: args["effect"] as? String ?? ""))
      }
    case "stillFrame":
      reply.run {
        try await MediaTools.stillFrame(
          of: URL(fileURLWithPath: args.string("source")),
          to: URL(fileURLWithPath: args.string("dest")))
        return nil
      }
    case "playSound":
      let key = registrar.lookupKey(forAsset: args.string("asset"))
      if let path = Bundle.main.path(forResource: key, ofType: nil) {
        if args["asMedia"] as? Bool == true {
          SoundPlayer.playAsMedia(path)
        } else {
          SoundPlayer.play(path)
        }
      }
      result(nil)
    case "diskSpace":
      // "Important usage" counts space the phone would free up for the
      // user, as Settings › General › iPhone Storage does.
      let values = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(
        forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
      result([
        "total": values?.volumeTotalCapacity ?? 0,
        "free": Int(values?.volumeAvailableCapacityForImportantUsage ?? 0),
      ])
    case "saveToPhotos":
      reply.run {
        await PhotosSaver.save(
          URL(fileURLWithPath: args.string("path")), album: args["album"] as? String)
      }
    case "render":
      let job = RenderJob(args, beat: beatHits(args))
      reply.run {
        try await self.renderer.render(job)
        return nil
      }
    case "renderProgress":
      result(Double(renderer.progress))
    case "cancelRender":
      renderer.cancel()
      result(nil)
    case "openPreview":
      let job = RenderJob(args, beat: beatHits(args))
      let at = args.double("at")
      Task { @MainActor in
        do {
          reply.send(
            try await MoviePreview.shared.open(
              job, at: at,
              beatFile: job.output.deletingLastPathComponent().appendingPathComponent("beat.caf")))
        } catch EngineError.cancelled {
          reply.send(FlutterError(code: "cancelled", message: nil, details: nil))
        } catch {
          reply.send(FlutterError(code: "failed", message: Reply.describe(error), details: nil))
        }
      }
    case "playPreview":
      MainActor.assumeIsolated { MoviePreview.shared.play() }
      result(nil)
    case "pausePreview":
      MainActor.assumeIsolated { MoviePreview.shared.pause() }
      result(nil)
    case "seekPreview":
      let seconds = args.double("seconds")
      Task { @MainActor in
        await MoviePreview.shared.seek(seconds)
        reply.send(nil)
      }
    case "previewPosition":
      result(MainActor.assumeIsolated { MoviePreview.shared.position })
    case "closePreview":
      MainActor.assumeIsolated { MoviePreview.shared.close() }
      result(nil)
    case "share":
      Task { @MainActor in
        Share.present(URL(fileURLWithPath: args.string("path")))
        reply.send(nil)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

extension RsVideoEnginePlugin {
  ///
  /// The beat's sounds in a render or preview call: app sound assets,
  /// found here on the main thread, each with the seconds after the
  /// beat's start it plays. One that can't be found is left out.
  ///
  fileprivate func beatHits(_ args: [String: Any]) -> [BeatHit] {
    (args["beatHits"] as? [[String: Any]] ?? []).compactMap { hit in
      guard let asset = hit["asset"] as? String,
        let path = Bundle.main.path(
          forResource: registrar.lookupKey(forAsset: asset), ofType: nil)
      else { return nil }
      return (url: URL(fileURLWithPath: path), at: (hit["at"] as? NSNumber)?.doubleValue ?? 0)
    }
  }
}

/* *****************************************
 *
 * Sends one answer back to Flutter on the main thread, turning thrown
 * errors into FlutterErrors.
 *
 */
final class Reply: @unchecked Sendable {
  private let result: FlutterResult

  ///
  /// Wraps Flutter's [result] callback.
  ///
  init(_ result: @escaping FlutterResult) {
    self.result = result
  }

  ///
  /// Sends [value] on the main thread.
  ///
  func send(_ value: Any?) {
    DispatchQueue.main.async { self.result(value) }
  }

  ///
  /// Runs [work] off the main thread and sends its value, or the error it
  /// threw: "cancelled" for a stopped render, "failed" for anything else.
  ///
  ///
  /// [error] in words to quote: the engine's own errors as they are, and
  /// the system's with their domain and number.
  ///
  static func describe(_ error: Error) -> String {
    switch error {
    case let engine as EngineError: return "\(engine)"
    default: return MediaTools.errorCode(error)
    }
  }

  func run(_ work: @escaping () async throws -> Any?) {
    Task.detached {
      do {
        self.send(try await work())
      } catch EngineError.cancelled {
        self.send(FlutterError(code: "cancelled", message: nil, details: nil))
      } catch {
        self.send(
          FlutterError(code: "failed", message: Self.describe(error), details: nil))
      }
    }
  }
}

/* *****************************************
 *
 * What can go wrong in the engine, in words for the log.
 *
 */
enum EngineError: Error {
  case cancelled
  case noVideoTrack
  case unreadable(String)
  case exportFailed(String)
}

/* *****************************************
 *
 * Reading typed values out of a call's arguments. A missing value reads
 * as empty or zero, which then fails where it's used with a clear error.
 *
 */
extension Dictionary where Key == String, Value == Any {
  ///
  /// The text under [key], or "" when missing.
  ///
  func string(_ key: String) -> String { self[key] as? String ?? "" }

  ///
  /// The whole number under [key], or 0 when missing.
  ///
  func int(_ key: String) -> Int { (self[key] as? NSNumber)?.intValue ?? 0 }

  ///
  /// The number under [key], or 0 when missing.
  ///
  func double(_ key: String) -> Double { (self[key] as? NSNumber)?.doubleValue ?? 0 }

  ///
  /// The true or false under [key], or false when missing.
  ///
  func bool(_ key: String) -> Bool { self[key] as? Bool ?? false }
}

/* *****************************************
 *
 * Finds the screen on top, to show the picker, camera and share sheet on.
 *
 */
@MainActor
enum TopScreen {
  ///
  /// The view controller currently showing, following any that are
  /// presented on top of the window's root.
  ///
  static func controller() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
    var top = window?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }
}

/* *****************************************
 *
 * The phone's share sheet for a finished movie.
 *
 */
@MainActor
enum Share {
  ///
  /// Opens the share sheet for the file at [url].
  ///
  static func present(_ url: URL) {
    guard let top = TopScreen.controller() else { return }
    let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    sheet.popoverPresentationController?.sourceView = top.view
    top.present(sheet, animated: true)
  }
}
