// swift-tools-version: 6.2
// Created by Tyler Hillsman on 12/02/26.
import PackageDescription

let package = Package(
    name: "Transactions",
    platforms: [.macOS(.v26)],
    products: [.executable(name: "Transactions", targets: ["Transactions"])],
    targets: [
        .target(name: "TransactionsCore"),
        .executableTarget(name: "Transactions", dependencies: ["TransactionsCore"], resources: [.copy("DemoAssets")]),
        .testTarget(name: "TransactionsCoreTests", dependencies: ["TransactionsCore", "Transactions"])
    ]
)
