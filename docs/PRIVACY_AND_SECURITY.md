# Privacy and security boundary

| Data | Storage and disclosure |
| --- | --- |
| Email, name, verification state, device sessions | Server account. Passwords use Argon2id. Server session tokens and challenges are stored as digests. The app uses a device-only Keychain item accessible while unlocked. |
| Profile, regional preferences, money, accounts, goals, watchlists, tasks, task lists and focus sessions | Private local storage plus authenticated PostgreSQL records and audit information. Demo never queues these records. |
| Apple Health data, manual wellness entries, wellness goals, mood, reminders, habit logs and journal | Remain on-device. HealthKit queries populate local memory. Optional water writes require a separate choice. Private records are held in a separate protected snapshot and excluded from the sync allowlist. |
| Receipt, journal and goal photos, wallpaper, imported file content | Local processing and protected files. Confirmed transaction fields can sync. No synchronized attachments, private bucket or upload URLs are enabled. |
| ELIO | Local rules first. Cloud processing is off by default. Enabling it permits unmatched text to go to the backend and Google Gemini. Separate controls authorize a financial summary and up to five saved memories. Chat retention and sync are separate choices. User-entered text can contain sensitive material. Avoid health details, secrets and bank files. |
| Notifications, widgets and watch | Notifications omit monetary amounts. An expiring shared Keychain snapshot exposes selected counts and shortcuts. Amounts require explicit opt-in and an unlocked app without a lock policy. Wellness counts and sharing actionable habit names with the paired watch require the wellness widget preference. |
| External sources | A manual World Bank fetch sends the chosen country and indicator. An optional server adapter retrieves public ECB reference rates. Opening source links contacts those sites. No advertising SDK, analytics beacon or tracking permission. |

## Controls

The app has a background privacy overlay, optional device authentication and password recovery. Device unlock protects an existing session. It cannot replace a rejected server session. Lock options are immediate, one, five or fifteen minutes and disabled. Hiding balances is a display preference. Anyone who can unlock an account can access its editors and exports. Do not rely on masking as authentication.

The production client requires HTTPS. Development permits localhost for the simulator and an optional short-lived pinned HTTPS connection to a private Mac for a debug launch. Development OTP delivery creates private outbox files. Avoid collecting real customer data on a development host. Change passwords or revoke sessions in Security. Sign out preserves unsynced work. The authenticated delete action requires the password and confirmation. It deletes server rows and clears the initiating device workspace. Local-only data on other devices, manual exports, provider retention and database backups require separate lifecycle policies. Export files are plaintext JSON and omit binary attachments. Save them privately.

Server authorization derives ownership from the validated session. Validation rejects private health field names and attachment fields. AI receives no raw database access. Structured provider responses must pass schema and content checks. Server limits cover OTPs, login, request frequency and usage. User-controlled free text cannot be guaranteed to exclude health information. Files are bounded and interpreted locally. No attachment is passed to a language model automatically.

## Before release

Replace all secrets exposed outside the deployment secret manager. Keep separate keys and database credentials per environment. Validate logs, proxy trust, key rotation, data recovery and deletion under independent review. App Attest, additional device controls, export encryption, distributed throttling and backup expiry policy remain review items. The in-app policy and privacy manifest are drafts. Reconcile actual processing and provider terms with the [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/), [privacy disclosures](https://developer.apple.com/app-store/app-privacy-details/) and [required reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api) before distribution.
