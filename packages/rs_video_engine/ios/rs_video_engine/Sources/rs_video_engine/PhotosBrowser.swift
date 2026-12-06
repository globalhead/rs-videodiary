import Flutter
import Photos
import UIKit

/* *****************************************
 *
 * Reads the Photos library for the app's own picker: the list of videos
 * and photos, their thumbnails, and copies of the ones picked.
 *
 * Everything here only reads. Originals are never changed, moved or
 * deleted. Reading needs Photos access; with limited access only the
 * items the user shared are seen.
 *
 */
enum PhotosBrowser {
  ///
  /// The app's Photos access: "full", "limited", "denied" or
  /// "notDetermined".
  ///
  static func access() -> String {
    name(PHPhotoLibrary.authorizationStatus(for: .readWrite))
  }

  ///
  /// Asks for Photos access (the system asks only the first time) and
  /// returns the answer, as [access] does.
  ///
  static func requestAccess() async -> String {
    name(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
  }

  ///
  /// Every video and photo the app may see, newest first: its id, "video",
  /// "live" or "photo", when it was taken, and a video's length.
  ///
  static func list() -> [[String: Any]] {
    let options = PHFetchOptions()
    options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
    options.predicate = NSPredicate(
      format: "mediaType == %d || mediaType == %d",
      PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
    let assets = PHAsset.fetchAssets(with: options)
    var items: [[String: Any]] = []
    items.reserveCapacity(assets.count)
    assets.enumerateObjects { asset, _, _ in
      var map: [String: Any] = ["id": asset.localIdentifier, "kind": kind(asset)]
      if let date = asset.creationDate { map["takenAt"] = milliseconds(date) }
      if asset.mediaType == .video { map["durationMs"] = Int(asset.duration * 1000) }
      items.append(map)
    }
    return items
  }

  ///
  /// A square JPEG thumbnail of about [size] pixels for the item [id], or
  /// nil when it can't be read. Fetched from iCloud when needed.
  ///
  static func thumbnail(id: String, size: Int) async -> FlutterStandardTypedData? {
    guard
      let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    else { return nil }
    let options = PHImageRequestOptions()
    options.deliveryMode = .highQualityFormat
    options.resizeMode = .fast
    options.isNetworkAccessAllowed = true
    let image: UIImage? = await withCheckedContinuation { continuation in
      PHImageManager.default().requestImage(
        for: asset, targetSize: CGSize(width: size, height: size),
        contentMode: .aspectFill, options: options
      ) { image, _ in continuation.resume(returning: image) }
    }
    guard let data = image?.jpegData(compressionQuality: 0.8) else { return nil }
    return FlutterStandardTypedData(bytes: data)
  }

  ///
  /// Copies the items [ids] into [tempDir], in that order, and describes
  /// each the way the system picker's results are described: path,
  /// "video" or "photo", when it was taken, and its id. A Live Photo
  /// comes as its short video. Items that can't be read are left out.
  ///
  static func copy(ids: [String], tempDir: String) async -> [[String: Any]] {
    let dir = URL(fileURLWithPath: tempDir, isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var byId: [String: PHAsset] = [:]
    PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
      .enumerateObjects { asset, _, _ in byId[asset.localIdentifier] = asset }
    var items: [[String: Any]] = []
    for id in ids {
      if let asset = byId[id], let item = await copy(asset, to: dir) { items.append(item) }
    }
    return items
  }

  ///
  /// Opens the system screen for choosing which photos the app may see,
  /// when the user allowed only some, and waits until it closes.
  ///
  @MainActor static func chooseMore() async {
    guard let top = TopScreen.controller() else { return }
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top) { _ in
        continuation.resume()
      }
    }
  }

  ///
  /// Opens the app's page in the Settings app, where Photos access is
  /// changed.
  ///
  @MainActor static func openSettings() {
    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
    UIApplication.shared.open(url)
  }

  ///
  /// Copies one item's file: the edited version when there is one,
  /// otherwise the original. Nil when it can't be read.
  ///
  private static func copy(_ asset: PHAsset, to dir: URL) async -> [String: Any]? {
    let isVideo = asset.mediaType == .video
    let isLive = !isVideo && asset.mediaSubtypes.contains(.photoLive)
    let wanted: [PHAssetResourceType] =
      isVideo
      ? [.fullSizeVideo, .video]
      : isLive ? [.fullSizePairedVideo, .pairedVideo] : [.fullSizePhoto, .photo]
    let resources = PHAssetResource.assetResources(for: asset)
    guard
      let resource = wanted.lazy.compactMap({ type in resources.first { $0.type == type } })
        .first
    else { return nil }
    let ext = (resource.originalFilename as NSString).pathExtension
    let fallback = isVideo || isLive ? "mov" : "jpg"
    let target = dir.appendingPathComponent(
      UUID().uuidString + "." + (ext.isEmpty ? fallback : ext))
    let options = PHAssetResourceRequestOptions()
    options.isNetworkAccessAllowed = true
    let written: Bool = await withCheckedContinuation { continuation in
      PHAssetResourceManager.default().writeData(
        for: resource, toFile: target, options: options
      ) { error in continuation.resume(returning: error == nil) }
    }
    guard written else { return nil }
    var map: [String: Any] = [
      "path": target.path,
      "kind": isVideo || isLive ? "video" : "photo",
      "originalId": asset.localIdentifier,
    ]
    if let date = asset.creationDate { map["takenAt"] = milliseconds(date) }
    return map
  }

  ///
  /// "video", "live" or "photo" for [asset].
  ///
  private static func kind(_ asset: PHAsset) -> String {
    if asset.mediaType == .video { return "video" }
    return asset.mediaSubtypes.contains(.photoLive) ? "live" : "photo"
  }

  ///
  /// [date] in milliseconds since 1970, the way Dart reads it.
  ///
  private static func milliseconds(_ date: Date) -> Int {
    Int(date.timeIntervalSince1970 * 1000)
  }

  ///
  /// The access [status] as the word the Dart side reads.
  ///
  private static func name(_ status: PHAuthorizationStatus) -> String {
    switch status {
    case .authorized: return "full"
    case .limited: return "limited"
    case .notDetermined: return "notDetermined"
    default: return "denied"
    }
  }
}
