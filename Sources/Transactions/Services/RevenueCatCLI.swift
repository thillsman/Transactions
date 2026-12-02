// Created by Tyler Hillsman on 12/02/26.
import Foundation
import CryptoKit
import TransactionsCore

struct RevenueCatCLI: Sendable {
    let customPath: String
    static var applicationDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/Transactions", directoryHint: .isDirectory)
    }
    var executable: URL? {
        let paths = [customPath, Self.applicationDirectory.appending(path: "bin/rc").path, "/opt/homebrew/bin/rc", "/usr/local/bin/rc", FileManager.default.homeDirectoryForCurrentUser.appending(path: ".local/bin/rc").path]
        return paths.first { !$0.isEmpty && FileManager.default.isExecutableFile(atPath: $0) }.map { URL(filePath: $0) }
    }
    func run(_ arguments: [String], timeout: TimeInterval = 40) async throws -> Data {
        guard let executable else { throw ServiceError.message("Install the RevenueCat CLI to continue.") }
        let result = try await ProcessRunner().run(executable: executable, arguments: arguments + ["--json", "--no-input"], timeout: timeout)
        guard result.code == 0 else {
            if result.code == 4 { throw ServiceError.message("Sign in to the RevenueCat CLI to load your projects.") }
            if result.code == 6 { throw ServiceError.rateLimited(60) }
            throw ServiceError.message("The RevenueCat CLI failed (exit \(result.code)). Check its path or reconnect in Settings.")
        }
        return result.data
    }
    func projects() async throws -> [Project] {
        struct Envelope: Decodable { let data: Items }
        struct Items: Decodable { let items: [Project] }
        return try JSONDecoder().decode(Envelope.self, from: await run(["projects", "list"])).data.items
    }
    func authenticated() async throws -> Bool {
        struct Envelope: Decodable { let data: State }
        struct State: Decodable { let authenticated: Bool }
        return try JSONDecoder().decode(Envelope.self, from: await run(["auth", "status"])).data.authenticated
    }
    func login() async throws {
        guard let executable else { throw ServiceError.message("Install the RevenueCat CLI first.") }
        let result = try await ProcessRunner().run(executable: executable, arguments: ["auth", "login", "--oauth", "--json"], timeout: 300)
        guard result.code == 0 else { throw ServiceError.message("CLI sign-in was cancelled or did not finish. Please try again.") }
    }
    static func install(in verificationDirectory: URL? = nil) async throws {
        struct Release: Decodable { let assets: [Asset] }
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/RevenueCat/cli/releases/tags/v0.1.7")!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw ServiceError.message("Could not load the official CLI release. Please try again.") }
        let release = try JSONDecoder().decode(Release.self, from: data)
        #if arch(arm64)
        let architecture = "arm64"
        #else
        let architecture = "amd64"
        #endif
        guard let archive = release.assets.first(where: { $0.name.lowercased().contains("darwin") && $0.name.lowercased().contains(architecture) && $0.name.hasSuffix(".tar.gz") }),
              let checksum = release.assets.first(where: { $0.name.lowercased().contains("checksum") && $0.name.hasSuffix(".txt") }) else {
            throw ServiceError.message("The official release's file names changed. Install using Homebrew or choose an existing rc binary.")
        }
        for asset in [archive, checksum] {
            guard asset.browser_download_url.scheme == "https", asset.browser_download_url.host == "github.com", asset.browser_download_url.path.hasPrefix("/RevenueCat/cli/releases/download/") else {
                throw ServiceError.message("The CLI release returned an unexpected download location.")
            }
        }
        async let archiveDownload = URLSession.shared.data(from: archive.browser_download_url)
        async let checksumDownload = URLSession.shared.data(from: checksum.browser_download_url)
        let ((archiveData, archiveResponse), (checksumData, checksumResponse)) = try await (archiveDownload, checksumDownload)
        guard (archiveResponse as? HTTPURLResponse)?.statusCode == 200, (checksumResponse as? HTTPURLResponse)?.statusCode == 200 else {
            throw ServiceError.message("The CLI download failed. Please try again.")
        }
        let hash = SHA256.hash(data: archiveData).map { String(format: "%02x", $0) }.joined()
        let lines = String(decoding: checksumData, as: UTF8.self).split(separator: "\n")
        guard lines.contains(where: { line in
            let fields = line.split(whereSeparator: \.isWhitespace)
            return fields.count == 2 && fields[0].lowercased() == hash && fields[1].trimmingCharacters(in: CharacterSet(charactersIn: "*")) == archive.name
        }) else { throw ServiceError.message("The CLI download did not match the official checksum.") }
        let destination = verificationDirectory ?? applicationDirectory.appending(path: "bin", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let staging = destination.appending(path: ".install-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        let archiveURL = staging.appending(path: "rc.tar.gz")
        try archiveData.write(to: archiveURL, options: .atomic)
        let extraction = try await ProcessRunner().run(executable: URL(filePath: "/usr/bin/tar"), arguments: ["-xzf", archiveURL.path, "-C", staging.path, "rc"])
        guard extraction.code == 0 else { throw ServiceError.message("Could not unpack the official CLI.") }
        let binary = staging.appending(path: "rc")
        let values = try binary.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { throw ServiceError.message("The CLI archive contained an unexpected file.") }
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: binary.path)
        let verification = try await ProcessRunner().run(executable: binary, arguments: ["--version"])
        guard verification.code == 0 else { throw ServiceError.message("The downloaded CLI could not run on this Mac.") }
        let final = destination.appending(path: "rc")
        if FileManager.default.fileExists(atPath: final.path) {
            _ = try FileManager.default.replaceItemAt(final, withItemAt: binary)
        } else { try FileManager.default.moveItem(at: binary, to: final) }
    }
}
