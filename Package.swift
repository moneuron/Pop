// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Pop",
    platforms: [.macOS(.v14)],
    targets: [
        // PopCore keeps the full optimizer: the parsing rules and
        // everything else with tests behind it lives here, and it costs seconds.
        .target(name: "PopCore"),
        // The app layer builds with -Osize to keep release builds fast while
        // Pop's hot paths stay in PopCore at -O.
        .executableTarget(
            name: "Pop",
            dependencies: ["PopCore"],
            // The locale JSON is copied into the bundle by build-app.sh and read
            // from the source folder in dev builds, so SwiftPM has nothing to do.
            exclude: ["locales"],
            swiftSettings: [.unsafeFlags(["-Osize"], .when(configuration: .release))]
        ),
        .testTarget(name: "PopCoreTests", dependencies: ["PopCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "PopUITests", dependencies: ["Pop"]),
    ]
)
