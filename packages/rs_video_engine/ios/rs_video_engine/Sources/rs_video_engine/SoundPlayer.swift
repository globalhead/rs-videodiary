import AudioToolbox
import Foundation

/* *****************************************
 *
 * Plays the app's short sound effects as system sounds: they follow the
 * ringer volume and stay quiet when the phone is on silent, and they don't
 * stop music that's playing. Each sound is loaded once and kept.
 *
 */
enum SoundPlayer {
  private static var loaded: [String: SystemSoundID] = [:]
  private static let lock = NSLock()

  ///
  /// Plays the sound file at [path]. Does nothing when it can't be read.
  ///
  static func play(_ path: String) {
    lock.lock()
    defer { lock.unlock() }
    var id = loaded[path]
    if id == nil {
      var made: SystemSoundID = 0
      let status = AudioServicesCreateSystemSoundID(URL(fileURLWithPath: path) as CFURL, &made)
      guard status == kAudioServicesNoError else { return }
      loaded[path] = made
      id = made
    }
    if let id { AudioServicesPlaySystemSound(id) }
  }
}
