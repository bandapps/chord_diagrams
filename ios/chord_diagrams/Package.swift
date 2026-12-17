// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "chord_diagrams",
    platforms: [
        .iOS("12.0"),
    ],
    products: [
        .library(name: "chord-diagrams", targets: ["chord_diagrams"]),
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "chord_diagrams",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
            ],
            path: "Sources/chord_diagrams",
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("include/chord_diagrams"),
            ],
            cxxSettings: [
                .unsafeFlags(["-std=c++20"]),
            ]
        ),
    ],
    cxxLanguageStandard: .cxx20
)
