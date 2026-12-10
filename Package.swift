// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "dwarfstd-org-dwarf",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Dwarfstd Dwarf", targets: ["Dwarfstd Dwarf"]),
        .library(name: "Dwarfstd Dwarf Test Support", targets: ["Dwarfstd Dwarf Test Support"]),
    ],
    targets: [
        .target(name: "Dwarfstd Dwarf"),
        .target(
            name: "Dwarfstd Dwarf Test Support",
            dependencies: [.target(name: "Dwarfstd Dwarf")],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "Dwarfstd Dwarf Tests",
            dependencies: [
                .target(name: "Dwarfstd Dwarf"),
                .target(name: "Dwarfstd Dwarf Test Support"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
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
