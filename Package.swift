// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CapgoCapacitorNativeLottie",
    platforms: [.iOS(.v16)],
    products: [
        .library(
            name: "CapgoCapacitorNativeLottie",
            targets: ["NativeLottiePlugin"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/ionic-team/capacitor.git", from: "9.0.0"),
        .package(url: "https://github.com/Cap-go/capacitor-native-surface.git", from: "9.0.0"), // native-surface (configured by sync hook)
    ],
    targets: [
        .target(
            name: "NativeLottiePlugin",
            dependencies: [
                .product(name: "Capacitor", package: "capacitor"),
                .product(name: "CapgoNativeSurfaceCore", package: "capacitor-native-surface"), // native-surface (configured by sync hook)
                .product(name: "CapgoCapacitorNativeSurface", package: "capacitor-native-surface"), // native-surface (configured by sync hook)
            ],
            path: "ios/Sources/NativeLottiePlugin",
            linkerSettings: [
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("UIKit")
            ]
        ),
        .testTarget(
            name: "NativeLottiePluginTests",
            dependencies: [
                "NativeLottiePlugin",
                .product(name: "CapgoNativeSurfaceCore", package: "capacitor-native-surface"), // native-surface (configured by sync hook)
            ],
            path: "ios/Tests/NativeLottiePluginTests"
        )
    ]
)
