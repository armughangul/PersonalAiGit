# LIVORA AI • 14 December 2026

**In progress.** This checkout contains a runnable iPhone application, private development API, PostgreSQL database, tests and infrastructure definitions. The local demo and account flows use different workspaces. The Railway API is online with private PostgreSQL. A signed distribution archive remains pending. The full [requirements matrix](FEATURE_MATRIX.md) lists evidence and gaps for all 54 sections of the [original brief](PRODUCT_REQUIREMENTS.md).

The latest signed build was installed and launched on the connected **iPhone 15 Pro Max**. After granting Local Network permission, the on-device readiness check to the Mac passed. See [the hardware report](DEVICE_VALIDATION.md) for the scope and [the private debug launcher](DEVELOPMENT_BRIDGE.md) to reconnect.

## Run the product

Open the [Xcode project](../apps/ios/LIVORA.xcodeproj), choose LIVORA and an iPhone simulator on iOS 26 or newer, and press ⌘R. Choose **Explore the demo**. Demo records are fictional. Use **Quick Add → Expense** or type “Aaj maine 1200 ka lunch kia” in ELIO. Confirm the draft, then open Finance to inspect the recorded expense. Reset the demo from Settings when finished.

For account testing, check [API readiness](http://localhost:3000/api/v1/health/ready), follow [environment setup](ENVIRONMENT_SETUP.md) if the service has stopped and use the [development mailbox](EMAIL_SETUP.md). The demo is independent of the local server. Release uses the Railway API. Staging retains a reserved hostname.

## Local verification

The final suites comprise **113 distinct passing tests**. Repeated runs on a second simulator are counted once. A separate Swift-to-API round trip also passed. See [reproduction commands and mandatory cases](TESTING.md).

| Check | Evidence |
| --- | --- |
| iPhone app and widget | Debug build and simulator launch passed. Generic iOS Release compiled with signing disabled. |
| Swift Testing | 83 tests in twelve suites passed on iPhone 18 Pro with iOS 27.0 and iPhone 13 mini with iOS 26.2. Includes ledger math, private state, receipt review, CSV, Excel, mixed PDF routing and conflict cases. |
| XCUITest | Four passed on iPhone 18 Pro. Tabs, Quick Add, cancel, expense save and history after relaunch, briefing privacy and bank direction picker. |
| watchOS | Separate LIVORAWatch simulator and embedded companion unsigned Release builds passed. The metadata processor skipped App Intents extraction for this target. No paired watch run. |
| Backend | Prisma Client generation, TypeScript checks, lint, production compilation and five unit tests passed. Eighteen HTTP integration tests passed with PostgreSQL. Local npm audit reported zero known vulnerabilities at the time of the checks. |
| Data | All three migrations applied. A synthetic PostgreSQL dump and restore passed. The repeated migration found nothing pending. Prisma reported no schema difference and seeding succeeded twice. Development uses PostgreSQL 17 on loopback port 55437. |
| API | NestJS returned ready on localhost port 3000. [OpenAPI](http://localhost:3000/api/v1/openapi.json) exposed 106 paths and 215 operations. TypeScript and Kotlin route bindings compiled. |
| Client integration | The macOS [bridge check](../infrastructure/test-swift-api.sh) used the Swift client with a synthetic account, OTP, session, profile and ledger. Verified email change, replayed batch and six deliveries of one operation restored a single expense. The temporary test account was deleted. |
| Infrastructure | One local HTTPS bridge test and two Railway SDK tests passed for staging and production definitions. Inactive GitHub Actions templates parsed locally. The release image started on a private Docker network with a 512 MB memory limit and PostgreSQL 17. The test confirmed rejection of a missing secret before migration, readiness on port 8123 from a second container, and retention of a modified setting after restart. The production API passed repeated HTTPS readiness checks on the Mac and a direct probe from the paired iPhone. Hosted CI remains disabled. |
| Visual review | [31 simulator screenshots](SCREENSHOTS.md) across two phone sizes include light, dark, larger text and increased contrast. Includes labelled screenshots in Arabic and Urdu. Physical performance and full accessibility remain open. |
| Secret handling | The ignored backend environment has owner-only permissions. A byte comparison found no copies of the configured Gemini key, JWT secrets or database URL in Git-visible files or the built debug and release iPhone bundles. This narrow check does not replace a security review. |

## Delivery by phase

| §51 | Implemented locally | Remaining check or dependency |
| --- | --- | --- |
| 01 Foundation | XcodeGen, SwiftUI, SwiftData, repository, NestJS, Prisma and versioned endpoints | Extend per-feature view models, DTOs and constraints |
| 02 Visual experience | Original art, native glass, adaptive scenery, audio, haptics, navigation and demo cycles | The reference reel was unavailable. Additional themes, accessibility, real audio, tactile and energy checks remain. |
| 03 Accounts | Email registration, OTP verification, recovery, sessions, local lock and onboarding | Verified sender, real delivery and biometric interaction |
| 04 Finance | Accounts, pay cycles, purchases, transfers, allowance, reserves, bills, goals and debt | Wider reconciliation, contract and rounding fixtures |
| 05 Offline | Owner-scoped snapshots, atomic linked operations, replay protection, salary conflict review and 10,000-operation queue test | Large histories, interrupted linked records and two-device stress |
| 06 Intelligence | Charts, comparisons, score estimate, affordability, projections and reports | Longitudinal validation beyond immutable snapshots and matched score fixtures |
| 07 Wellness | Opt-in HealthKit boundary, manual metrics, water, mood and reminders | Device permission and observer behavior |
| 08 Productivity | Planner, habit schedules, journal, focus and ambient audio | Calendar, background and interruption checks |
| 09 ELIO | English and Roman Urdu intents, speech controls, native proposals, opt-in Gemini proxy, memory and briefing | Live provider output, conversational range and eligible Apple hardware |
| 10 Data entry | Vision, receipt details, CSV, limited XLSX, statement PDFs, screenshots, duplicate review | Real-world OCR and bank layout coverage |
| 11 Research | Public data adapters, watchlist, ECB thresholds, manual alerts and business scenarios | Licensed coverage and live delivery |
| 12 Apple platforms | App Intents, authenticated Siri, interactive widgets, Live Activity and optional embedded watch build | Paired hardware, signed companion and Dynamic Island checks |
| 13 Commercial | StoreKit 2, development product configuration, export and deletion | Real storefront restore, final terms, retention and compliance |
| 14 Deployment | GitHub-linked Docker build, startup migrations and seed, optional Railway IaC | Staging smoke test, email delivery and backup validation |
| 15 QA | Build and test results above, visual fixes and documentation | Physical performance, accessibility, independent security and distribution checks |

## External services

The server accepted a development Gemini key in its private environment. A model-list request returned HTTP 200 and listed the configured gemini-2.5-flash model. No live generation was requested. Automated tests use provider doubles. Rotate the chat-shared credential before hosted use and review separate quotas. Email codes used private local delivery. No real emails, paid creative jobs, purchases, remote pushes, deployments or Apple uploads were made.

Continue with [next steps](NEXT_STEPS.md), [known limitations](KNOWN_LIMITATIONS.md), [Railway](RAILWAY_DEPLOYMENT.md) and [signing and TestFlight](TESTFLIGHT_SETUP.md).
