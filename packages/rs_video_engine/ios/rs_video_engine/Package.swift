// swift-tools-version: 5.9
// The iPhone side of the video diary, built by Flutter with Swift Package Manager.

import PackageDescription

let package = Package(
    name: "rs_video_engine",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .library(name: "rs-video-engine", targets: ["rs_video_engine"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "rs_video_engine",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ]
        )
    ]
)
