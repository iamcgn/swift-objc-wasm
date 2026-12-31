// swift-tools-version: 6.2
// mehrankmlf/EasyCrypto, unmodified: its market caps (419320825566) need a 64-bit Int.
// `web` is a swiftui-web checkout beside this file, `app` the app's.
import PackageDescription

let package = Package(
    name: "EasyCryptoWeb",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "EasyCrypto", targets: ["EasyCrypto"])],
    dependencies: [
        .package(name: "SwiftUIWeb", path: "web", traits: ["CoreData"]),
        .package(name: "Shadows", path: "web/Packages/Shadows", traits: ["CoreData"]),
        .package(name: "UIKitWeb", path: "web/Packages/UIKitWeb"),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit.git", from: "0.49.0"),
    ],
    targets: [
        .executableTarget(
            name: "EasyCrypto",
            dependencies: [
                .product(name: "SwiftUI", package: "SwiftUIWeb"),
                .product(name: "SwiftUIWebCanvas", package: "SwiftUIWeb"),
                .product(name: "WebCoreData", package: "SwiftUIWeb"),
                .product(name: "UIKit", package: "UIKitWeb"),
                .product(name: "Foundation", package: "Shadows", condition: .when(platforms: [.wasi])),
                .product(name: "Combine", package: "Shadows", condition: .when(platforms: [.wasi])),
                .product(name: "CoreData", package: "Shadows", condition: .when(platforms: [.wasi])),
                .product(name: "SafariServices", package: "Shadows", condition: .when(platforms: [.wasi])),
                .product(name: "os", package: "Shadows", condition: .when(platforms: [.wasi])),
            ],
            path: "app/EasyCrypto",
            exclude: ["Info.plist", "Launch Screen.storyboard", "Preview Content", "Persistance/CoinsDB.xcdatamodeld"],
            resources: [.process("Assets.xcassets")],
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-z", "-Xlinker", "stack-size=8388608"], .when(platforms: [.wasi]))],
            plugins: [.plugin(name: "CoreDataModel", package: "SwiftUIWeb")]
        ),
    ]
)
