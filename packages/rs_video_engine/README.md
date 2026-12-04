# rs_video_engine

The iPhone side of Ridiculously Simple Video Diary, as a local Flutter
plugin. The app talks to it only through `VideoEngine` in
`lib/rs_video_engine.dart`, so tests can use a fake.

The Swift code is in `ios/rs_video_engine/Sources/rs_video_engine/`:

| File                        | Does                                                        |
| --------------------------- | ----------------------------------------------------------- |
| `RsVideoEnginePlugin.swift` | Takes the channel calls and answers on the main thread      |
| `LibraryPicker.swift`       | Photos picker (videos, Live Photos, photos) and the camera  |
| `MediaTools.swift`          | Reads, cuts and converts single videos and photos            |
| `PhotosAlbum.swift`         | Saves videos to a named album in Photos                     |
| `MovieRenderer.swift`       | Joins clips into a 16:9 movie with black bars and captions  |

Flutter builds it with Swift Package Manager (`ios/rs_video_engine/Package.swift`).
The podspec is only there in case the app goes back to CocoaPods.
