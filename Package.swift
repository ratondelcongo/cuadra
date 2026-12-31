// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Cuadra",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "CuadraCore"),
        .executableTarget(name: "Cuadra", dependencies: ["CuadraCore"]),
        .testTarget(name: "CuadraCoreTests", dependencies: ["CuadraCore"]),
        .testTarget(name: "CuadraTests", dependencies: ["Cuadra", "CuadraCore"]),
    ]
)
