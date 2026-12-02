<!-- Created by Tyler Hillsman on 12/02/26. -->
# Transactions

Native macOS 26+ menu bar app. SwiftUI views, AppKit popover/window host, Swift 6 concurrency. No third-party runtime dependencies.

- Keep credentials in the macOS Keychain. Never commit session cookies, real customer data, signing keys, or research captures.
- All screenshot/demo data must be synthetic. Production views render the demo.
- App version means the customer's last-seen version, never purchase-time version. Pending, missing and failed lookups are distinct.
- Preserve the read-only network allowlist in the companion CLI. The private RevenueCat dashboard API may change.
- `swift test` tests the core model. Use `Scripts/develop.sh` for local build/test/package through the Studio storage wrapper.
- Release signing and notarization run in GitHub Actions. Local app builds are development-only; do not silently publish unsigned releases.
- Never add AI coauthors to commits. New file headers credit Tyler Hillsman.
