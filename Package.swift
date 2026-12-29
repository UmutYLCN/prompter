// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Prompter",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Prompter", targets: ["Prompter"])
    ],
    targets: [
        .executableTarget(
            name: "Prompter",
            path: "Sources/Prompter",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon")
            ]
        )
    ]
)
