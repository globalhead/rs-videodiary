import AVFoundation
import Photos
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/* *****************************************
 *
 * Opens the system Photos picker for videos, Live Photos and photos, and
 * copies each picked item into the app's temporary folder.
 *
 * The picker needs no Photos permission, and the originals are only read.
 * Live Photos arrive as their short video. Each item's date comes from the
 * file's own metadata.
 *
 */
final class LibraryPicker: NSObject, PHPickerViewControllerDelegate {
  private var continuation: CheckedContinuation<[PHPickerResult], Never>?

  ///
  /// Shows the picker, waits for the choice, and returns one map per item
  /// that could be copied: its path, "video" or "photo", and when it was
  /// taken in milliseconds.
  ///
  @MainActor func pick(tempDir: String) async -> [[String: Any]] {
    guard let top = TopScreen.controller() else { return [] }
    var config = PHPickerConfiguration(photoLibrary: .shared())
    config.filter = .any(of: [.videos, .livePhotos, .images])
    config.selectionLimit = 0
    config.selection = .ordered
    config.preferredAssetRepresentationMode = .current
    let picker = PHPickerViewController(configuration: config)
    picker.delegate = self
    let results = await withCheckedContinuation { continuation in
      self.continuation = continuation
      top.present(picker, animated: true)
    }
    let dir = URL(fileURLWithPath: tempDir, isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var items: [[String: Any]] = []
    for result in results {
      if let item = await Self.copyPicked(result, to: dir) { items.append(item) }
    }
    return items
  }

  ///
  /// Closes the picker and hands the choice to the waiting [pick].
  ///
  func picker(
    _ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]
  ) {
    Task { @MainActor in
      picker.dismiss(animated: true)
      self.continuation?.resume(returning: results)
      self.continuation = nil
    }
  }

  ///
  /// Copies one picked item: a video as it is, a Live Photo as its video
  /// with its still picture alongside, anything else as a photo. Nil when
  /// the item couldn't be read.
  ///
  private static func copyPicked(_ result: PHPickerResult, to dir: URL) async -> [String: Any]? {
    let provider = result.itemProvider
    if provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier),
      let url = await copyFile(provider, type: UTType.movie, to: dir)
    {
      return item(url, kind: "video", date: await MediaTools.videoDate(url), id: result.assetIdentifier)
    }
    if provider.canLoadObject(ofClass: PHLivePhoto.self),
      let url = await copyLiveVideo(provider, to: dir)
    {
      let still =
        provider.hasItemConformingToTypeIdentifier(UTType.image.identifier)
        ? await copyFile(provider, type: UTType.image, to: dir) : nil
      return item(
        url, kind: "video", date: await MediaTools.videoDate(url), id: result.assetIdentifier,
        still: still)
    }
    if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier),
      let url = await copyFile(provider, type: UTType.image, to: dir)
    {
      return item(url, kind: "photo", date: MediaTools.photoDate(url), id: result.assetIdentifier)
    }
    return nil
  }

  ///
  /// The map the Dart side reads for one item: its path, kind, date, the
  /// library's id of the original and, for a Live Photo, its still picture.
  ///
  private static func item(
    _ url: URL, kind: String, date: Date?, id: String?, still: URL? = nil
  ) -> [String: Any] {
    var map: [String: Any] = ["path": url.path, "kind": kind]
    if let still { map["stillPath"] = still.path }
    if let date { map["takenAt"] = Int(date.timeIntervalSince1970 * 1000) }
    // The picker reports the library's id even without Photos access.
    if let id { map["originalId"] = id }
    return map
  }

  ///
  /// Copies the item's file of [type] into [dir]. The system deletes its
  /// own copy when the callback returns, so the copy happens inside it.
  ///
  private static func copyFile(
    _ provider: NSItemProvider, type: UTType, to dir: URL
  ) async -> URL? {
    await withCheckedContinuation { continuation in
      provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
        guard let url else { return continuation.resume(returning: nil) }
        let target = dir.appendingPathComponent(
          UUID().uuidString + "." + (url.pathExtension.isEmpty ? "dat" : url.pathExtension))
        do {
          try FileManager.default.copyItem(at: url, to: target)
          continuation.resume(returning: target)
        } catch {
          continuation.resume(returning: nil)
        }
      }
    }
  }

  ///
  /// Writes the short video of a Live Photo into [dir]. Nil when it has
  /// none or it can't be written.
  ///
  private static func copyLiveVideo(_ provider: NSItemProvider, to dir: URL) async -> URL? {
    let live: PHLivePhoto? = await withCheckedContinuation { continuation in
      provider.loadObject(ofClass: PHLivePhoto.self) { object, _ in
        continuation.resume(returning: object as? PHLivePhoto)
      }
    }
    guard let live,
      let resource = PHAssetResource.assetResources(for: live)
        .first(where: { $0.type == .pairedVideo })
    else { return nil }
    let target = dir.appendingPathComponent(UUID().uuidString + ".mov")
    return await withCheckedContinuation { continuation in
      PHAssetResourceManager.default().writeData(
        for: resource, toFile: target, options: nil
      ) { error in
        continuation.resume(returning: error == nil ? target : nil)
      }
    }
  }
}

/* *****************************************
 *
 * Opens the camera to record a video, and copies the recording into the
 * app's temporary folder.
 *
 */
final class CameraRecorder: NSObject, UIImagePickerControllerDelegate,
  UINavigationControllerDelegate
{
  private var continuation: CheckedContinuation<URL?, Never>?

  ///
  /// Records a video and returns its map for the Dart side, dated now.
  /// Nil when cancelled or when the phone has no camera.
  ///
  @MainActor func record(tempDir: String) async -> [String: Any]? {
    guard UIImagePickerController.isSourceTypeAvailable(.camera),
      let top = TopScreen.controller()
    else { return nil }
    let camera = UIImagePickerController()
    camera.sourceType = .camera
    camera.mediaTypes = [UTType.movie.identifier]
    camera.cameraCaptureMode = .video
    camera.videoQuality = .typeHigh
    camera.videoMaximumDuration = 120
    camera.delegate = self
    let recorded = await withCheckedContinuation { continuation in
      self.continuation = continuation
      top.present(camera, animated: true)
    }
    guard let recorded else { return nil }
    let dir = URL(fileURLWithPath: tempDir, isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let target = dir.appendingPathComponent(UUID().uuidString + ".mov")
    do {
      try FileManager.default.moveItem(at: recorded, to: target)
    } catch {
      return nil
    }
    return [
      "path": target.path, "kind": "video",
      "takenAt": Int(Date().timeIntervalSince1970 * 1000),
    ]
  }

  ///
  /// Closes the camera and hands over the recording.
  ///
  func imagePickerController(
    _ picker: UIImagePickerController,
    didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
  ) {
    let url = info[.mediaURL] as? URL
    Task { @MainActor in
      picker.dismiss(animated: true)
      self.continuation?.resume(returning: url)
      self.continuation = nil
    }
  }

  ///
  /// Closes the camera without a recording.
  ///
  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    Task { @MainActor in
      picker.dismiss(animated: true)
      self.continuation?.resume(returning: nil)
      self.continuation = nil
    }
  }
}
