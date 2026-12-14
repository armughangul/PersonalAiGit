# Environment setup

Local development used macOS 26.6.2 on Apple silicon, Xcode 27.0 build 27A266a, Swift 6.4 in Swift 6 language mode, iOS 27 SDK with minimum 26.0, watchOS 27 SDK, XcodeGen 2.47.0, Node 24.6.0, npm 11.5.1 and PostgreSQL 17.12. This checkout began with a README, ignore file and Git remote. No repository-specific instructions or existing implementation were present.

## iPhone simulator

From the Git root open the included Xcode project. XcodeGen is only needed after changing the target graph or source-file list.

```sh
open apps/ios/LIVORA.xcodeproj
xcrun simctl list devices available
```

Select **LIVORA**, an iPhone running iOS 26 or later, then Run. To reproduce the project after adding sources use `(cd apps/ios && xcodegen generate)`. Edit project.yml first. It rewrites Info.plist files and project settings. No third-party iOS packages are required. Debug includes Local.storekit in the Run action. Demo works offline without email, an Apple ID or server. The debug-only launch argument `-previewDemo` selects the demo when no account session exists. `-freshDemo` also resets that workspace. Never use a simulator containing personal data for test runs.

## Local accounts

Follow [backend startup](../backend/README.md) for the existing native development cluster or a clean Docker installation. On the original machine check the service first. Never overwrite an existing .env or initialize a new cluster over a live directory.

```sh
curl --fail http://localhost:3000/api/v1/health/ready
cd backend
.local/pg/bin/pg_ctl -D .local/data status
```

If PostgreSQL is stopped, use the start command in the backend guide. If the API is stopped, run the following from backend after dependency installation.

```sh
npm run generate
npm run build
npm run migrate
npm run seed
npm start
```

Debug uses http://localhost:3000 from the simulator. Leave demo before registering. The local outbox is restricted to the developer account. Use a fictional address and [local email instructions](EMAIL_SETUP.md). OTPs expire. A local provider never sends a real message. The API uses two independent JWT secrets and the local connection URL in backend/.env, which must be owner-readable only. To enable optional features see [Gemini](GEMINI_SETUP.md) or set MARKET_DATA_PROVIDER=ecb and restart. Grant no device permissions until a specific feature needs them.

## Staging and production

Release and physical iPhone Debug builds target the Railway production API. To test local accounts on a phone, launch with the [temporary development bridge](DEVELOPMENT_BRIDGE.md). A normal relaunch returns to Railway. Replace the reserved Staging origin in project.yml only after deploying an independent staging service and regenerate both Xcode projects. Never put server secrets in build settings or launch arguments. On a physical phone localhost points at the phone. Choose an authorized HTTPS staging service, team, registered bundle IDs and entitlements as described in [TestFlight setup](TESTFLIGHT_SETUP.md). Keep test and production accounts in separate environments. Use separate installations or clean test devices when switching origins.
