# Reproduce the checks

Run from the repository root. Use an isolated simulator. The UI suite records a fictional entry in the demo and leaves it there. Do not run UI tests against personal accounts. To reset only demo records use Settings → Reset demo.

```sh
xcrun simctl list devices available
cd apps/ios
xcodebuild test -project LIVORA.xcodeproj -scheme LIVORA \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' \
  -parallel-testing-enabled NO -collect-test-diagnostics never
xcodebuild build -project LIVORA.xcodeproj -scheme LIVORA \
  -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO
xcodebuild build -project LIVORA.xcodeproj -scheme LIVORAWatch \
  -destination 'generic/platform=watchOS Simulator'
```

Replace the simulator name and OS with a local iOS 26 or newer pair if needed. Test diagnostics collection is disabled in the example to avoid gathering unrelated device logs. Run the backend setup in [backend/README.md](../backend/README.md) first. The commands below assume a running local server, two distinct databases and development mail.

```sh
(cd backend && npm run generate && npm run typecheck && npm run lint && npm run build)
(cd backend && npm test && npm run migrate:test && npm run test:e2e)
(cd .railway && npm ci && npm run check && npm test)
infrastructure/test-swift-api.sh
curl --fail http://localhost:3000/api/v1/health/ready
```

The last integration check compiles the actual Apple networking client, entry, queue and ledger on macOS. It uses a random example.test account and in-memory credentials, reads the private local code, confirms the session, submits six copies of one operation, restores the ledger, verifies a single expense, then deletes the test account. The Node integration suite uses independent provider doubles. No provider billing is necessary.

Run `sh infrastructure/test-railway.sh` with Docker running for the [Railway release image test](RAILWAY_DEPLOYMENT.md). It uses a separate disposable PostgreSQL database.

## Mandatory scenarios

| Case | Evidence |
| --- | --- |
| 01 | FinanceTests.spendingPlan and backend allowance test. PKR 200,000 minus 108,500, 15,000 and 40,000 leaves 36,500. Twelve days gives 3,041.67. |
| 02–03 | FinanceTests.percentageChangeAndZeroDenominator and backend tests. Changes of 20,000 / 57.14% and 68.18%, plus zero baseline |
| 04–05 | Transfer, unassigned cash, savings and credit settlement tests. Repayment does not duplicate a purchase. |
| 06 | HTTP replay tests and Swift integration round trip against real PostgreSQL |
| 07 | Scheduled pay creates no deposit. Coverage includes date changes, month end, top-up and salary in opening balances. |
| 08 | Production projection engine checks 50,000 × 60 = 3,000,000 with no return. |
| 09 | LifeTests missing permissions, sleep overlap, manual fallback, DST, water and private snapshots |
| 10 | HTTP owner and account-link isolation, including conflict and deletion paths |

Other cases include refund, recurring costs, categories, budget suggestions, import dates and duplicates, receipt items, English and Roman Urdu parsing, persistence and conflict decisions, profile dates, habit schedules, focus pause, OTP abuse, refresh replay, logout, deletion, AI schema validation, usage and provider failures. See [status](IMPLEMENTATION_STATUS.md) for executed counts. The simulator smoke suite navigates the tabs and Quick Add, fills an expense, closes the app and checks the merchant after launch via the transaction-history route.

## Manual acceptance

Review the [screen gallery](SCREENSHOTS.md). On hardware exercise biometric and password fallback, locked-device protection, app switcher privacy, denied and partial Health access, water writes, interruptions, VoiceOver, receipt glare, speech locale changes, Live Activities, watch communication, StoreKit test sessions, low power and long-session energy. Use multiple synthetic accounts on two devices. Test disconnected edits to the same entry, delayed token rotation, server-side revocation, one-device deletion, logout with unsent changes and local attachment recovery. Verify a real email and consented model response only after provider authorization. Hosted CI and physical checks remain pending.

## Import fixtures

In Finance, open Import and choose a file. A small UTF-8 example follows. Use the active currency and save one entry manually. Import the same file again and confirm the duplicate warning before skipping the row.

```csv
date,merchant,amount,category,type,currency,id
2026-12-01,"Corner, Market","1,250.00",Groceries,expense,PKR,demo-001
2026-12-02,Book refund,500,Shopping,refund,PKR,demo-002
```

Files are capped at 12 MB. CSV accepts up to 1,000 records, 64 columns and roughly 8,000 characters per field. Include date and amount once each. Merchant can be supplied as description. Use ISO dates or dd/MM/yyyy, periods for decimals and commas only for thousands groups inside quoted values. Quoted fields can contain newlines and doubled quotes. Transaction type controls direction and defaults to expense. Check the type even when an amount has a minus sign.

For statements use a date, description and trailing amount with two decimals, for example `2026-12-01 Bakery 250.00`. Use unlocked documents up to 50 pages and fewer than 300,000 bytes of extracted text. The reader performs on-device OCR on up to 10 pages without selectable text. Only the first 1,000 lines are considered. Unsupported lines can be skipped, so compare the review list with the source before saving. A screenshot with matching statement lines offers those transactions. Other images enter receipt review. The mixed PDF test builds real PDF pages and supplies a deterministic recognition response. Verify recognition accuracy separately on representative images.

The same column names work for a single-sheet XLSX with standard sheet1.xml, text or Excel serial dates, and plain values. Blank cells are allowed in optional columns. The reader supports stored and deflated XML parts up to 4 MB each. It checks decompressed length and CRC, refuses formula cells, and never writes archive members to disk. Export as a values-only UTF-8 CSV for encrypted, multi-sheet, oversized or unusual files. The synthetic Statement.xlsx and Formula.xlsx fixtures under apps/ios/LIVORATests were generated with XlsxWriter. They exercise real ZIP compression, shared strings, a date serial, an empty field, an external transaction ID and formula rejection. XlsxWriter is only a fixture authoring tool.

## Extended simulator and local checks

Run the test scheme on a dedicated simulator. The included Local.storekit file is copied into the test bundle. MembershipTests creates isolated StoreKitTest sessions, resets their simulated transactions, exercises renewal and expiry, verifies a refund, and checks grace and billing retry entitlement state. No App Store login or real purchase is needed. The suite also contains statement template, private URL restrictions, safe deep link, morning briefing privacy, duplicate salary review, interaction timing, replay and larger fixture tests. See the [temporary iPhone bridge](DEVELOPMENT_BRIDGE.md) for the signed-device check.

For bank statements select the direction convention before picking the file. Bank mode treats positive amounts as income, and card mode treats negative amounts as refunds. A type column is authoritative in single-amount files. Debit and credit columns must have just one positive side per row. Posting date, narration, reference number, money in and money out are among the recognized headings. Text statements accept trailing CR or DR. Review the extracted row numbers, skipped text lines and totals by type before confirming each draft. The parser cannot infer every bank's transfer or repayment rules.

For the optional companion build run the following from the repository root.

```sh
cd apps/ios
xcodegen generate --spec project-watch.yml
xcodebuild -project LIVORACompanion.xcodeproj -scheme LIVORA -configuration Release \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```
