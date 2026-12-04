import Photos

/* *****************************************
 *
 * Saves videos to a named album in the Photos library.
 *
 * Making and filling an album needs access to the library. When the user
 * only allows adding to Photos, the video is still saved, just without
 * the album.
 *
 */
enum PhotosAlbum {
  ///
  /// Saves the video at [url] into [album], making the album the first
  /// time. Answers "saved", "savedWithoutAlbum" or "notAllowed".
  ///
  static func save(_ url: URL, album: String) async -> String {
    var full = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    if full == .notDetermined {
      full = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }
    if full == .authorized || full == .limited {
      if (try? await saveIntoAlbum(url, album: album)) != nil { return "saved" }
    }
    var add = PHPhotoLibrary.authorizationStatus(for: .addOnly)
    if add == .notDetermined {
      add = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    }
    guard add == .authorized || add == .limited || full == .authorized || full == .limited
    else { return "notAllowed" }
    do {
      try await PHPhotoLibrary.shared().performChanges {
        _ = PHAssetCreationRequest.creationRequestForAssetFromVideo(atFileURL: url)
      }
      return "savedWithoutAlbum"
    } catch {
      return "notAllowed"
    }
  }

  ///
  /// Adds the video to the album in one change, so it's never left half
  /// saved.
  ///
  private static func saveIntoAlbum(_ url: URL, album: String) async throws {
    let collection = try await findOrMake(album)
    try await PHPhotoLibrary.shared().performChanges {
      let asset = PHAssetCreationRequest.creationRequestForAssetFromVideo(atFileURL: url)
      guard let placeholder = asset?.placeholderForCreatedAsset,
        let change = PHAssetCollectionChangeRequest(for: collection)
      else { return }
      change.addAssets([placeholder] as NSArray)
    }
  }

  ///
  /// The album called [title], made if it doesn't exist yet.
  ///
  private static func findOrMake(_ title: String) async throws -> PHAssetCollection {
    if let found = find(title) { return found }
    let made = IdentifierBox()
    try await PHPhotoLibrary.shared().performChanges {
      made.value = PHAssetCollectionChangeRequest
        .creationRequestForAssetCollection(withTitle: title)
        .placeholderForCreatedAssetCollection.localIdentifier
    }
    guard let identifier = made.value,
      let album = PHAssetCollection.fetchAssetCollections(
        withLocalIdentifiers: [identifier], options: nil
      ).firstObject
    else { throw EngineError.exportFailed("album \(title)") }
    return album
  }

  ///
  /// The user's album called [title], if there is one.
  ///
  private static func find(_ title: String) -> PHAssetCollection? {
    let options = PHFetchOptions()
    options.predicate = NSPredicate(format: "title = %@", title)
    return PHAssetCollection.fetchAssetCollections(
      with: .album, subtype: .albumRegular, options: options
    ).firstObject
  }
}

/* *****************************************
 *
 * Carries the new album's id out of the Photos change block, which may run
 * on another thread.
 *
 */
private final class IdentifierBox: @unchecked Sendable {
  var value: String?
}
