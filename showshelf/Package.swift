// swift-tools-version:6.0
import PackageDescription

let reactor: [String] = ["-Xclang-linker", "-mexec-model=reactor"]

let package = Package(
    name: "ShowKit",
    platforms: [.macOS(.v14), .iOS(.v18)],
    products: [
        .library(name: "ShowKit", targets: ["ShowKit"]),
        .executable(name: "showsort", targets: ["showsort"]),
    ],
    targets: [
        .target(name: "ShowKit"),
        .executableTarget(name: "showsort", dependencies: ["ShowKit"]),
        .executableTarget(
            name: "ShowKitWasm", dependencies: ["ShowKit"],
            swiftSettings: [.enableExperimentalFeature("Extern")],
            linkerSettings: [.unsafeFlags(reactor, .when(platforms: [.wasi]))]),
        .testTarget(name: "ShowKitTests", dependencies: ["ShowKit", "showsort"], exclude: ["Corpus"]),
    ])
