// swift-tools-version: 6.2
import PackageDescription
import Foundation
let plist = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Info.plist").path

let package = Package(
    name: "MacOSCalendar",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "macos-calendar", targets: ["MacOSCalendar"])],
    targets: [.executableTarget(name: "MacOSCalendar", swiftSettings: [.unsafeFlags(["-parse-as-library"])], linkerSettings: [.unsafeFlags(["-sectcreate", "__TEXT", "__info_plist", plist].flatMap { ["-Xlinker", $0] })])]
)
