// Created by Tyler Hillsman on 12/02/26.
import Foundation
import Darwin

struct ProcessOutput: Sendable {
    let data: Data
    let error: Data
    let code: Int32
}

final class ProcessRunner: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false
    func run(executable: URL, arguments: [String], timeout: TimeInterval = 40) async throws -> ProcessOutput {
        try await withTaskCancellationHandler {
            try await Task.detached(priority: .utility) { [self] in
                try execute(executable: executable, arguments: arguments, timeout: timeout)
            }.value
        } onCancel: { self.cancel() }
    }
    private func cancel() {
        lock.lock(); cancelled = true; let current = process; lock.unlock()
        if current?.isRunning == true { current?.terminate() }
    }
    private func execute(executable: URL, arguments: [String], timeout: TimeInterval) throws -> ProcessOutput {
        let directory = FileManager.default.temporaryDirectory.appending(path: "Transactions-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: directory) }
        let outputURL = directory.appending(path: "stdout")
        let errorURL = directory.appending(path: "stderr")
        FileManager.default.createFile(atPath: outputURL.path, contents: nil, attributes: [.posixPermissions: 0o600])
        FileManager.default.createFile(atPath: errorURL.path, contents: nil, attributes: [.posixPermissions: 0o600])
        let output = try FileHandle(forWritingTo: outputURL)
        let error = try FileHandle(forWritingTo: errorURL)
        defer { try? output.close(); try? error.close() }
        let child = Process()
        child.executableURL = executable
        child.arguments = arguments
        child.standardOutput = output
        child.standardError = error
        child.standardInput = FileHandle.nullDevice
        child.currentDirectoryURL = directory
        // GUI-launched apps do not inherit shell configuration. Use explicit paths and a predictable PATH.
        child.environment = ["HOME": FileManager.default.homeDirectoryForCurrentUser.path,
                             "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin",
                             "LANG": "en_US.UTF-8", "NO_COLOR": "1"]
        let finished = DispatchSemaphore(value: 0)
        child.terminationHandler = { _ in finished.signal() }
        lock.lock()
        guard !cancelled else { lock.unlock(); throw CancellationError() }
        process = child
        do { try child.run() } catch { process = nil; lock.unlock(); throw error }
        lock.unlock()
        defer { lock.lock(); process = nil; lock.unlock() }
        if finished.wait(timeout: .now() + timeout) == .timedOut {
            child.terminate()
            if finished.wait(timeout: .now() + 2) == .timedOut {
                kill(child.processIdentifier, SIGKILL)
                _ = finished.wait(timeout: .now() + 2)
            }
            throw ServiceError.message("The CLI request timed out. Please try again.")
        }
        lock.lock(); let wasCancelled = cancelled; lock.unlock()
        if wasCancelled { throw CancellationError() }
        let attrs = try FileManager.default.attributesOfItem(atPath: outputURL.path)
        guard ((attrs[.size] as? NSNumber)?.intValue ?? 0) < 16 * 1024 * 1024 else { throw ServiceError.message("The CLI returned too much data.") }
        return ProcessOutput(data: try Data(contentsOf: outputURL), error: try Data(contentsOf: errorURL), code: child.terminationStatus)
    }
}
