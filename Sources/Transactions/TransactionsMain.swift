// Created by Tyler Hillsman on 12/02/26.
import AppKit
import Foundation

@main enum TransactionsMain {
    @MainActor static func main() async {
        if CommandLine.arguments.dropFirst().first == "--cli" {
            let code = await CompanionCLI.run(Array(CommandLine.arguments.dropFirst(2)))
            exit(code)
        }
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}
