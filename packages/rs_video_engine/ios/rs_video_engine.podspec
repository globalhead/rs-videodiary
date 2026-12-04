#
# Only used if the app ever goes back to CocoaPods. The app builds this
# plugin with Swift Package Manager (rs_video_engine/Package.swift).
#
Pod::Spec.new do |s|
  s.name             = 'rs_video_engine'
  s.version          = '0.1.0'
  s.summary          = 'The iPhone video side of Ridiculously Simple Video Diary.'
  s.description      = 'Picks media, cuts clips, saves to Photos and renders movies with AVFoundation.'
  s.homepage         = 'https://github.com/globalhead/rs-videodiary'
  s.license          = { :type => 'Proprietary' }
  s.author           = { 'globalhead' => 'https://github.com/globalhead' }
  s.source           = { :path => '.' }
  s.source_files     = 'rs_video_engine/Sources/rs_video_engine/**/*.swift'
  s.dependency 'Flutter'
  s.platform = :ios, '16.0'
  s.frameworks = 'AVFoundation', 'Photos', 'PhotosUI', 'UniformTypeIdentifiers'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
