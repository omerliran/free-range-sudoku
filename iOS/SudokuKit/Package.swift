// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SudokuKit",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [
        .library(name: "SudokuKit", targets: ["SudokuKit"]),
        .executable(name: "sudoku-tool", targets: ["SudokuTool"]),
    ],
    targets: [
        .target(name: "SudokuKit"),
        .executableTarget(name: "SudokuTool", dependencies: ["SudokuKit"]),
        .testTarget(name: "SudokuKitTests", dependencies: ["SudokuKit"]),
    ]
)
