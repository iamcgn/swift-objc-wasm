// swift-tools-version: 6.0
// What a 64-bit Int must do (patches/int64): Core prints the same on a 64-bit computer and on
// wasm32 with the -int64 SDK, and each argument of Trap stops the program. run.sh checks both.
import PackageDescription

let package = Package(
    name: "Int64Checks",
    platforms: [.macOS(.v15)],
    targets: [.executableTarget(name: "Core"), .executableTarget(name: "Trap")],
    swiftLanguageModes: [.v5]
)
