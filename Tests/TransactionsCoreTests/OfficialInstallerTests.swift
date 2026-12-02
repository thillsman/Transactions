// Created by Tyler Hillsman on 12/02/26.
import Foundation
import Testing
@testable import Transactions

struct OfficialInstallerTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["TRANSACTIONS_VERIFY_INSTALLER"] == "1"))
    func officialReleaseDownloadsVerifiesAndRuns() async throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let destination = root.appending(path: ".build/installer-verification")
        try await RevenueCatCLI.install(in: destination)
        let result = try await ProcessRunner().run(executable: destination.appending(path: "rc"), arguments: ["--version"])
        #expect(result.code == 0)
        #expect(String(decoding: result.data, as: UTF8.self).contains("0.1.7"))
    }
}
