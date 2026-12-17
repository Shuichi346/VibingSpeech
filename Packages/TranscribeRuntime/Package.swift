// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "TranscribeRuntime",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "TranscribeRuntime", targets: ["TranscribeRuntime"])
    ],
    targets: [
        .binaryTarget(
            name: "CTranscribe",
            url:
                "https://github.com/handy-computer/transcribe.cpp/releases/download/v0.6.0/TranscribeCpp.xcframework.zip",
            checksum: "f28118bb9223a5165319fff039af5ba0c8d645b55840ea9644c7d9ca88363ccd"
        ),
        .target(name: "TranscribeRuntime", dependencies: ["CTranscribe"]),
        .testTarget(name: "TranscribeRuntimeTests", dependencies: ["TranscribeRuntime"]),
    ]
)
