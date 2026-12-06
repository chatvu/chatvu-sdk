// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "TopicsChat",
    platforms: [.iOS(.v16)],
    products: [.library(name: "TopicsChat", targets: ["TopicsChat"])],
    targets: [.target(name: "TopicsChat", path: "sdk/ios/Sources/TopicsChat")]
)
