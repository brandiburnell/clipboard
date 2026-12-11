// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Clipboard",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Clipboard", path: "Sources/Clipboard")
    ]
)
