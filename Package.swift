// swift-tools-version: 6.4

import PackageDescription

let platformsWithoutWASI: [Platform] = [
    .macOS,
    .macCatalyst,
    .iOS,
    .watchOS,
    .tvOS,
    .visionOS,
    .driverKit,
    .linux,
    .android,
    .windows,
]

// Overrides methods of NotificationCenter that only Darwin's Foundation declares open.
#if canImport(Darwin)
    let testExclusions: [String] = []
#else
    let testExclusions = ["FoundationTests/NotificationCenterTests.swift"]
#endif

let package = Package(
    name: "OpenCombine-OpenCombine",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "OpenCombine", targets: ["OpenCombine"]),
        .library(name: "OpenCombineDispatch", targets: ["OpenCombineDispatch"]),
        .library(name: "OpenCombineFoundation", targets: ["OpenCombineFoundation"]),
        .library(name: "OpenCombineShim", targets: ["OpenCombineShim"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
        .package(url: "https://github.com/rule-codes/ownership", branch: "main"),
    ],
    targets: [
        .target(name: "OpenCombine Helpers Shims"),
        .target(
            name: "OpenCombine",
            dependencies: [
                .target(
                    name: "OpenCombine Helpers Shims",
                    condition: .when(platforms: platformsWithoutWASI)
                ),
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Product Macro", package: "product"),
            ],
            swiftSettings: [.define("WASI", .when(platforms: [.wasi]))]
        ),
        .target(
            name: "OpenCombineDispatch",
            dependencies: [.target(name: "OpenCombine")]
        ),
        .target(
            name: "OpenCombineFoundation",
            dependencies: [
                .target(name: "OpenCombine"),
                .target(
                    name: "OpenCombine Helpers Shims",
                    condition: .when(platforms: platformsWithoutWASI)
                ),
            ]
        ),
        .target(
            name: "OpenCombineShim",
            dependencies: [
                .target(name: "OpenCombine"),
                .target(
                    name: "OpenCombineDispatch",
                    condition: .when(platforms: platformsWithoutWASI)
                ),
                .target(
                    name: "OpenCombineFoundation",
                    condition: .when(platforms: platformsWithoutWASI)
                ),
            ]
        ),
        .testTarget(
            name: "OpenCombineTests",
            dependencies: [
                .target(name: "OpenCombine"),
                .target(
                    name: "OpenCombineDispatch",
                    condition: .when(platforms: platformsWithoutWASI)
                ),
                .target(
                    name: "OpenCombineFoundation",
                    condition: .when(platforms: platformsWithoutWASI)
                ),
            ],
            exclude: testExclusions,
            swiftSettings: [
                .unsafeFlags(["-enable-testing"]),
                .swiftLanguageMode(.v5),
                .define("WASI", .when(platforms: [.wasi])),
            ]
        ),
        .testTarget(
            name: "OpenCombine Fork Tests",
            dependencies: [
                .target(name: "OpenCombine"),
                .target(name: "OpenCombineFoundation"),
            ],
        ),
    ],
    swiftLanguageModes: [.v6],
    cxxLanguageStandard: .cxx17
)

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
