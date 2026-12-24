// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DiskSpaceMonitor",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "DiskMonitorCore",
            targets: ["DiskMonitorCore"]
        ),
        .executable(
            name: "DiskSpaceMonitor",
            targets: ["DiskSpaceMonitor"]
        ),
        .executable(
            name: "DiskSpaceWidgetExtension",
            targets: ["DiskSpaceWidgetExtension"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "DiskMonitorCore",
            dependencies: [],
            path: "Sources/DiskMonitorCore"
        ),
        .executableTarget(
            name: "DiskSpaceMonitor",
            dependencies: ["DiskMonitorCore"],
            path: "Sources/DiskSpaceMonitor",
            exclude: ["Info.plist"],
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "DiskSpaceWidgetExtension",
            dependencies: ["DiskMonitorCore"],
            path: "Sources/DiskSpaceWidgetExtension",
            exclude: ["Info.plist"]
        ),
        .testTarget(
            name: "DiskMonitorCoreTests",
            dependencies: ["DiskMonitorCore"],
            path: "Tests/DiskMonitorCoreTests"
        )
    ]
)
