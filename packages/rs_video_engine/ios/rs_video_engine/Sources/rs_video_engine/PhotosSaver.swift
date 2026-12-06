import Photos

/* *****************************************
 *
 * Saves finished movies to the camera roll.
 *
 * Only "add to Photos" access is asked for: the app never reads or
 * changes anything else in the library.
 *
 */
enum PhotosSaver {
  ///
  /// Saves the video at [url] to the camera roll. Returns false when the
  /// user doesn't allow adding to Photos, or saving failed.
  ///
  static func save(_ url: URL) async -> Bool {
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
}
