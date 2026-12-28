// swift-tools-version: 5.9
import PackageDescription

// Google's MediaPipe Decision Maker 1.5.0. The same files and checksums as in
// https://github.com/google-ai-edge/mediapipe, but only the four parts this game needs (26 MB).
// Google's own package makes Xcode copy the whole repository first, and that is about 1 GB.
let google = "https://dl.google.com/cpdc/20261217-205727/"
let package = Package(
    name: "MediaPipeDecision",
    platforms: [.iOS(.v15)],
    products: [.library(name: "MediaPipeTasksDecision", targets: ["MediaPipeTasksDecision", "MediaPipeTasksCommonBinary", "MediaPipeTasksRuntime", "MediaPipeTasksGpuRuntime", "MediaPipeTasksLinker"])],
    targets: [
        .binaryTarget(name: "MediaPipeTasksDecision", url: google + "MediaPipeTasksDecision-1.5.0.xcframework.zip", checksum: "916c972ba285a138387589608d247efb5aaccca1c0ee4e5aaeab3c72c3377ca8"),
        .binaryTarget(name: "MediaPipeTasksCommonBinary", url: google + "MediaPipeTasksCommon-1.5.0.xcframework.zip", checksum: "e278678352d660429ffac8b5dd9d3bccb0cbef85cf14b279975a369f8bd264e5"),
        .binaryTarget(name: "MediaPipeTasksRuntime", url: google + "MediaPipeTasksRuntime-1.5.0.xcframework.zip", checksum: "760ee9162e2952036d58a47f4b0eef55d43024f5641658994ad3af8f3ce10ddf"),
        .binaryTarget(name: "MediaPipeTasksGpuRuntime", url: google + "MediaPipeTasksGpuRuntime-1.5.0.xcframework.zip", checksum: "4e6adb73d4906aca5d6a6ddb711699d594b4502f5bcffb260138294f9d68386e"),
        .target(name: "MediaPipeTasksLinker", resources: [.copy("PrivacyInfo.xcprivacy")]),
    ])
