// swift-tools-version: 6.4

import PackageDescription

let supportedPlatforms: [Platform] = [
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
    .wasi,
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
        .package(url: "https://github.com/rule-codes/ownership", branch: "main")
    ],
    targets: [
        .target(name: "COpenCombineHelpers"),
        .target(
            name: "OpenCombine",
            dependencies: [
                .target(
                    name: "COpenCombineHelpers",
                    condition: .when(platforms: supportedPlatforms.filter { $0 != .wasi })
                ),
                .product(name: "Ownership", package: "ownership"),
            ],
            exclude: [
                "RootProtocols.swift.gyb",
                "Concurrency/Publisher+Concurrency.swift.gyb",
                "Publishers/Publishers.Encode.swift.gyb",
                "Publishers/Publishers.MapKeyPath.swift.gyb",
                "Publishers/Publishers.Catch.swift.gyb",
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
                    name: "COpenCombineHelpers",
                    condition: .when(platforms: supportedPlatforms.filter { $0 != .wasi })
                ),
            ]
        ),
        .target(
            name: "OpenCombineShim",
            dependencies: [
                .target(name: "OpenCombine"),
                .target(
                    name: "OpenCombineDispatch",
                    condition: .when(platforms: supportedPlatforms.filter { $0 != .wasi })
                ),
                .target(
                    name: "OpenCombineFoundation",
                    condition: .when(platforms: supportedPlatforms.filter { $0 != .wasi })
                ),
            ]
        ),
        .testTarget(
            name: "OpenCombineTests",
            dependencies: [
                .target(name: "OpenCombine"),
                .target(
                    name: "OpenCombineDispatch",
                    condition: .when(platforms: supportedPlatforms.filter { $0 != .wasi })
                ),
                .target(
                    name: "OpenCombineFoundation",
                    condition: .when(platforms: supportedPlatforms.filter { $0 != .wasi })
                ),
            ],
            exclude: testExclusions,
            swiftSettings: [
                .unsafeFlags(["-enable-testing"]),
                .define("WASI", .when(platforms: [.wasi])),
            ]
        ),
        .testTarget(
            name: "OpenCombine Fork Tests",
            dependencies: [
                .target(name: "OpenCombine"),
                .target(name: "OpenCombineFoundation"),
            ],
            path: "Fork Tests"
        ),
    ],
    swiftLanguageModes: [.v5],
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
            .treatWarning("DeprecatedDeclaration", as: .warning),
        ]
}
