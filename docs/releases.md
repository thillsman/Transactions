<!-- Created by Tyler Hillsman on 12/02/26. -->
# Releases

The **Notarized Release** workflow runs manually from `main`. It tests the committed source, builds a universal app, imports a Developer ID Application identity into a temporary keychain, signs with hardened runtime, submits to Apple's notary service, staples and validates the ticket, and checks Gatekeeper before publishing. A failure blocks publication.

The hosted runner is `macos-26`, with Xcode 26.6 selected explicitly. This stable pair was present in the official runner image inventory checked December 2, 2026. Local development was also checked with Xcode 27.2. The workflow verifies its selected toolchain at the start; update the pin deliberately if GitHub retires the image.

## Repository secrets

Configure these through GitHub's encrypted Actions secrets, never through committed files:

| Secret | Value |
|---|---|
| `DEVELOPER_ID_P12_BASE64` | Base64-encoded Developer ID Application identity, including private key |
| `DEVELOPER_ID_P12_PASSWORD` | Password protecting the P12 |
| `ASC_PRIVATE_KEY` | App Store Connect API key contents for notarization |
| `ASC_KEY_ID` | API key identifier |
| `ASC_ISSUER_ID` | API key issuer identifier |

The signing identity must be **Developer ID Application**, not Apple Development or App Store Distribution. The runner deletes the temporary keychain and credential files at the end. Fork pull requests never run the release workflow.

Transactions direct releases use **1881 Digital, LLC** (team `N7GL745M5L`) for Developer ID signing and notarization. The current certificate expires January 1, 2028; replace the encrypted signing identity before that date.

## Publish

1. Update `MARKETING_VERSION` and the monotonically increasing `BUILD_NUMBER` in `version.env`.
2. Add `releases/<version>.md`, test and review the change, and push it to `main`.
3. Run **Notarized Release** on `main`, supplying `v<version>` as its tag. The workflow refuses a version mismatch or an existing release.
4. Download the ZIP and verify its SHA256SUMS, signature, stapled ticket and Gatekeeper assessment. Open the downloaded app and check the feed.
5. Preserve the public `release-receipt.json` in the repository's release records. It includes source commit, workflow run, notary submission ID, archive checksum and matching binary/dSYM UUIDs.
6. Download the workflow's compressed symbols to `releases/symbols/<version>/` (ignored by Git). Verify their checksum and UUIDs against the receipt. GitHub's temporary artifact retention is not a permanent symbol backup.

The release assets are the universal app ZIP, SHA256SUMS, and the text receipt. No credentials, real customer data, or research captures belong in the repository, release notes, or release assets.

App Store/TestFlight distribution would require a separate Xcode Cloud workflow. These GitHub releases are direct Developer ID distribution.
