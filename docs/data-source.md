<!-- Created by Tyler Hillsman on 12/02/26. -->
# Data source

Verified December 2, 2026 against RevenueCat CLI 0.1.7 and authenticated dashboard responses. No customer captures or credentials are included in this repository.

The official CLI supports individual subscription transactions, but has no account-wide recent transaction feed. Its release build deliberately ignores base-URL overrides. Its OAuth token is rejected by the dashboard's private developer API.

Transactions therefore uses two CLI surfaces:

- The official `rc` binary provides project/catalog access and browser OAuth.
- The app's built-in read-only companion (`Transactions --cli`) provides the dashboard feed and customer version enrichment, using a separate dashboard session stored in the macOS Keychain. It is part of this repository and the signed app; it is not an official RevenueCat command.

The sign-in host captures only RevenueCat's first-party authentication cookie. Native requests send that session token as an `Authorization: Bearer` credential; the private API rejects a replayed browser cookie header. Analytics cookies are neither retained nor sent by the companion. A pending sign-in stays in Keychain until access is verified or the user chooses Forget Sign-In.

Verified dashboard routes, on `https://app.revenuecat.com`:

- `GET /v1/developers/me/transactions?limit=…` — account feed.
- `start_from=<last_purchase_ms>` — next page, older than that cursor. The app overlaps the boundary by one millisecond and deduplicates stable transaction IDs to include equal-time purchases. A full repeated boundary is reported as incomplete rather than skipped.
- `GET /v1/developers/me/apps/{project_id}/subscribers/{encoded_app_user_id}` — customer metadata, including `last_seen_app_version` and `last_seen_mobile_app`.
- Customer links: `/projects/{project_id}/customers/{encoded_app_user_id}`.

Feed `app.id` is the legacy project identifier (without v2's `proj` prefix). It is not the store-app identifier. The optional last-seen app filter uses the customer's `last_seen_mobile_app`, explicitly labelled as such.

Version filtering uses **last-seen app version**, not version at purchase. A renewal can refer to a customer last seen on an older version. Pending lookups are not Unknown; Unknown means the lookup succeeded but RevenueCat supplied no version. Failed lookups are retried and remain visibly incomplete. Customer metadata is cached in memory briefly to reduce API requests.

Date boundaries use the Mac's local calendar and time zone. Price ranges use the feed's `revenue` field in USD, with nonoverlapping preset boundaries: Free = 0, Under $10 = (0,10), $10–$50 = [10,50), $50–$100 = [50,100), $100+ = [100,∞). Custom bounds are inclusive.

The dashboard API is private and can change without notice. The companion allows only the fixed RevenueCat origin and specific read-only routes, plus session refresh. It cannot refund, cancel, edit, or delete customer data. Filtering runs locally on paginated results; the UI reports progress until the selected date range has been read.
