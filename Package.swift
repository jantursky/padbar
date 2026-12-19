// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Padbar",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "PadbarKit", targets: ["PadbarKit"]),
        .executable(name: "padbarctl", targets: ["padbarctl"]),
        .executable(name: "Padbar", targets: ["Padbar"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-protobuf.git", from: "1.44.0"),
        .package(url: "https://github.com/apple/swift-certificates.git", from: "1.23.1"),
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
    ],
    targets: [
        .target(
            name: "PadbarKit",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
                .product(name: "X509", package: "swift-certificates"),
            ]
        ),
        .executableTarget(
            name: "padbarctl",
            dependencies: [
                "PadbarKit",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .executableTarget(name: "Padbar", dependencies: ["PadbarKit"]),
        .testTarget(name: "PadbarKitTests", dependencies: ["PadbarKit"]),
        .testTarget(name: "PadbarAppTests", dependencies: ["Padbar", "PadbarKit"]),
    ]
)
