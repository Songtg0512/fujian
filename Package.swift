// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FuJian",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "FuJian", targets: ["FuJian"]),
        .executable(name: "fujian-cli", targets: ["FuJianCLI"])
    ],
    targets: [
        .target(
            name: "FuJianCore",
            path: "Sources/FuJianCore"
        ),
        .executableTarget(
            name: "FuJian",
            dependencies: ["FuJianCore"],
            path: "Sources/FuJian",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UserNotifications")
            ]
        ),
        .executableTarget(
            name: "FuJianCLI",
            dependencies: ["FuJianCore"],
            path: "Sources/FuJianCLI"
        ),
        .testTarget(
            name: "FuJianCoreTests",
            dependencies: ["FuJianCore"],
            path: "Tests/FuJianCoreTests"
        ),
        .testTarget(
            name: "FuJianTests",
            dependencies: ["FuJian", "FuJianCore"],
            path: "Tests/FuJianTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
