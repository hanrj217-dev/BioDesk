// swift-tools-version: 5.8
import PackageDescription
let package = Package(name: "BioDesk", platforms: [.macOS(.v13)], products: [.executable(name: "BioDesk", targets: ["BioDesk"])], targets: [.executableTarget(name: "BioDesk", resources: [.copy("Resources")])])
