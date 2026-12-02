<!-- Created by Tyler Hillsman on 12/02/26. -->
# Transactions

A small Mac menu bar app for following RevenueCat transactions. Open the feed from the menu bar, drag it into a window, and keep your filters between launches.

Requires macOS 26 or later. Built with SwiftUI and AppKit, with no third-party runtime dependencies.

| Menu bar panel | Regular window |
|---|---|
| ![Menu bar panel with Paper Finch and Copper Timer transactions](docs/images/transactions-menu-bar.png) | ![Native window with Paper Finch and Copper Timer transactions](docs/images/transactions-window.png) |

Both screenshots use the real app views with synthetic transactions from two fictional apps. [Demo artwork and capture details](docs/demo-artwork.md).

## Install

1. Download the ZIP from [Releases](https://github.com/thillsman/Transactions/releases/latest).
2. Unzip it and move **Transactions.app** to Applications.
3. Open Transactions and connect RevenueCat.

The release workflow builds a universal app for Apple Silicon and Intel, signs it with Developer ID, and notarizes and staples it before publishing.

Transactions detects an existing RevenueCat CLI. If you need it, **Install RevenueCat CLI** downloads the official native binary and verifies its published checksum. Homebrew and Node aren't required. The app installs its own copy in `~/Library/Application Support/Transactions/bin/rc`, leaving other installations alone. You can also choose an existing binary in Settings.

## Connect RevenueCat

The official CLI uses RevenueCat's browser OAuth flow and keeps its own credentials. If you've already signed into `rc`, Transactions reuses that login for project discovery.

The recent transaction feed needs a separate dashboard sign-in: the official CLI doesn't currently expose the account-wide feed, and its OAuth token isn't accepted by that private endpoint. Transactions opens a dedicated RevenueCat sign-in window and keeps its session in the macOS Keychain. The window closes once feed access is verified. A pending session survives a transient verification failure, so the app can retry without another credential entry. It never reads or saves your password. Use **Forget Sign-In** in Settings to remove both connected and pending dashboard sessions.

The private dashboard API can change without notice. See [Data source](docs/data-source.md) for the endpoints, version semantics, and limitations. Transactions is an independent project and isn't affiliated with RevenueCat.

## Use

- Browse transactions newest first, grouped by day. Click a row to open its customer using normal macOS link handling: RevenueCat's app when installed, or the browser. Its context menu can copy customer and transaction IDs.
- Filter by project, environment, status, date, country or region, store, USD price, and last-seen app version. Multiple values within a group match any selected value; separate groups combine.
- App version means the **customer's last-seen app version**, not the version at purchase. Version choices load when you open the filter. Missing values appear as **Unknown** after a successful lookup; pending or failed lookups don't count as Unknown. The optional last-seen app choice refers to the app on which the customer was last seen.
- Status shortcuts include Paid Only, No Family Shared, and Trials & Conversions. Custom date and price ranges are supported.
- All filters, including search, survive relaunch. Version selections are cleared when you choose a different project.
- The feed refreshes every **30 seconds while Transactions runs**, including with its window closed. It refreshes after wake and reconnect, pauses during sleep or while offline, and backs off on errors or rate limits.
- Older transactions load until the selected date range is complete. The app shows progress while reading history or checking customer versions. Day totals sum the loaded matching purchase amounts in USD.
- Settings includes optional launch at login and menu bar visibility. Closing a window keeps Transactions running; Quit stops fetching.

Keyboard shortcuts: **⌘R** refreshes, **⌘F** searches, **⌘0** opens the transaction window, **⇧⌘0** returns to the menu bar, and **⌘,** opens Settings.

## Privacy

RevenueCat account and customer data goes directly between this Mac and RevenueCat. Transactions has no server, analytics, or crash-reporting service. It stores the dashboard session in Keychain and filters in UserDefaults. Transactions and customer versions are cached in memory; the companion CLI uses private temporary output files that are removed after each request. Customer versions are refreshed after five minutes.

Installing the official CLI contacts GitHub. App icons may load from the image URLs supplied by RevenueCat. Credentials and real customer data are excluded from this repository and its screenshots.

## Build

Install Xcode 26 or later and select its command-line tools. The package uses Swift 6.2 and targets macOS 26.

```sh
Scripts/develop.sh test
Scripts/develop.sh package
```

The development app is written to `dist/Transactions.app` and is ad-hoc signed. When the Studio storage helper is present, these scripts lease central DerivedData automatically; otherwise SwiftPM uses the repository's ignored `.build` directory. Open `Package.swift` in Xcode to work on the source.

To use the real views with synthetic data:

```sh
open dist/Transactions.app --args --demo --window
```

The icon is original AppKit vector artwork. Rebuild its PNG and ICNS with `Scripts/develop.sh icon`.

## Companion CLI

The read-only companion is built into the signed app executable:

```sh
/Applications/Transactions.app/Contents/MacOS/Transactions --cli help
/Applications/Transactions.app/Contents/MacOS/Transactions --cli auth-status
/Applications/Transactions.app/Contents/MacOS/Transactions --cli auth-check
/Applications/Transactions.app/Contents/MacOS/Transactions --cli transactions
/Applications/Transactions.app/Contents/MacOS/Transactions --cli transactions --sandbox
```

Its JSON output includes customer information; handle it as private data. This companion is part of Transactions, not an official RevenueCat CLI command. It can read transactions and customer version metadata and refresh its session; it cannot modify purchases or customers.

## Releases and contributions

[Release setup](docs/releases.md) documents signing, notarization, checksums, and the manual GitHub Actions workflow. Issues and pull requests are welcome. Use synthetic fixtures and screenshots, and include relevant test results.

[MIT](LICENSE) · Tyler Hillsman
