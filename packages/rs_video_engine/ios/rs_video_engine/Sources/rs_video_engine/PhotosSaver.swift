import Foundation
import Photos

/* *****************************************
 *
 * Saves finished movies, and clips when the app's setting says so, to the
 * camera roll.
 *
 * A movie only needs "add to Photos" access. Putting a clip into an album
 * needs the library access the app already asks for to show originals;
 * without it the clip still goes to the camera roll.
 *
 */
enum PhotosSaver {
  /// Where the id of each album the app made is remembered, by name.
  private static let albumKey = "rsVideoEngine.albumIds"

  ///
  /// Saves the video at [url] to the camera roll, and into [album] when
  /// given and the library may be read. Returns false when the user
  /// doesn't allow adding to Photos, or saving failed.
  ///
  static func save(_ url: URL, album: String? = nil) async -> Bool {
    if let album, await libraryAccess() {
      do {
        let collection = try await albumNamed(album)
        try await PHPhotoLibrary.shared().performChanges {
          let request = PHAssetCreationRequest.creationRequestForAssetFromVideo(atFileURL: url)
          if let collection, let placeholder = request?.placeholderForCreatedAsset {
            PHAssetCollectionChangeRequest(for: collection)?.addAssets(
              [placeholder] as NSArray)
          }
        }
        return true
      } catch {
        return false
      }
    }
    var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
    if status == .notDetermined {
      status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    }
    guard status == .authorized || status == .limited else { return false }
    do {
      try await PHPhotoLibrary.shared().performChanges {
        _ = PHAssetCreationRequest.creationRequestForAssetFromVideo(atFileURL: url)
      }
      return true
    } catch {
      return false
    }
  }

  ///
  /// Whether the library may be read, asking the first time.
  ///
  private static func libraryAccess() async -> Bool {
    var status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    if status == .notDetermined {
      status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }
    return status == .authorized || status == .limited
  }

  ///
  /// The album called [name]: the one the app made before, else one the
  /// user has with that name, else a new one. Nil when it can't be made.
  ///
  private static func albumNamed(_ name: String) async throws -> PHAssetCollection? {
    var ids = UserDefaults.standard.dictionary(forKey: albumKey) as? [String: String] ?? [:]
    if let id = ids[name],
      let known = PHAssetCollection.fetchAssetCollections(
        withLocalIdentifiers: [id], options: nil
      ).firstObject
    {
      return known
    }
    let options = PHFetchOptions()
    options.predicate = NSPredicate(format: "title = %@", name)
    if let found = PHAssetCollection.fetchAssetCollections(
      with: .album, subtype: .albumRegular, options: options
    ).firstObject {
      ids[name] = found.localIdentifier
      UserDefaults.standard.set(ids, forKey: albumKey)
      return found
    }
    var newId: String?
    try await PHPhotoLibrary.shared().performChanges {
      newId = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(
        withTitle: name
      ).placeholderForCreatedAssetCollection.localIdentifier
    }
    guard let newId else { return nil }
    ids[name] = newId
    UserDefaults.standard.set(ids, forKey: albumKey)
    return PHAssetCollection.fetchAssetCollections(
      withLocalIdentifiers: [newId], options: nil
    ).firstObject
  }
}
