// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "FitnessLogKit",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v26),
        // Yalnızca `swift test` ile simülatörsüz test için; uygulama macOS'a dağıtılmaz.
        .macOS(.v26),
    ],
    products: [
        .library(name: "Domain", targets: ["Domain"]),
        .library(name: "DataLayer", targets: ["DataLayer"]),
        .library(name: "UI", targets: ["UI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.12.1")
    ],
    targets: [
        .target(name: "Domain"),
        .target(
            name: "DataLayer",
            dependencies: [
                "Domain",
                .product(name: "GRDB", package: "GRDB.swift"),
            ],
            resources: [.process("Resources")]
        ),
        .target(
            name: "UI",
            dependencies: ["Domain"],
            resources: [.process("Resources")]
        ),
        // Testlerde paylaşılan repository fake'leri; ürün olarak dışa açılmaz.
        .target(name: "TestSupport", dependencies: ["Domain"]),
        .testTarget(name: "DomainTests", dependencies: ["Domain", "TestSupport"]),
        .testTarget(name: "DataLayerTests", dependencies: ["DataLayer", "TestSupport"]),
        .testTarget(name: "UIModuleTests", dependencies: ["UI", "TestSupport"]),
    ]
)
