# LIVORA AI

Your Life, Intelligently Managed.

LIVORA is a native iPhone planner for pay cycles, day-to-day spending, goals, habits and wellness. ELIO answers local questions and drafts actions for review. This repository is a development build. See [verified scope](docs/IMPLEMENTATION_STATUS.md), [limitations](docs/KNOWN_LIMITATIONS.md) and [screenshots](docs/SCREENSHOTS.md).

<p>
  <img src="docs/screenshots/welcome.png" width="225" alt="Welcome with a sunrise over the valley">
  <img src="docs/screenshots/today.png" width="225" alt="Today with safe spending and tasks">
  <img src="docs/screenshots/insights.png" width="225" alt="Cycle analytics">
</p>

## Try it

1. Open [LIVORA.xcodeproj](apps/ios/LIVORA.xcodeproj), choose the LIVORA scheme and an iPhone simulator on iOS 26 or later. Run with ⌘R.
2. Select **Explore the demo**. The workspace is an isolated PKR example with repeated pay cycles. Use the plus in the spending card to add an expense. Ask ELIO “Aaj maine 1200 ka lunch kia” and review the proposal. Leave or reset the demo from Settings.
3. For simulator accounts in Debug, start the [local server and database](backend/README.md) on port 3000. The local server sends verification codes to a private outbox. See [email setup](docs/EMAIL_SETUP.md).

On a physical iPhone, Debug and Release use the production Railway API by default. For local testing, follow the [private Mac connection guide](docs/DEVELOPMENT_BRIDGE.md). The override lasts only for that process. See [device checks](docs/DEVICE_VALIDATION.md). The optional [iPhone and Watch project](apps/ios/LIVORACompanion.xcodeproj) embeds the companion.

## Deploy the API

Follow the [Railway checklist](docs/RAILWAY_DEPLOYMENT.md) before pushing to the connected branch. Keep the service root at the repository root. The [Dockerfile](Dockerfile) builds the backend and runs migrations and seed data on startup. Configure PostgreSQL, JWT secrets and the readiness path in Railway. Test the same image against a disposable database with `sh infrastructure/test-railway.sh`.

## Project guide

- [Setup](docs/ENVIRONMENT_SETUP.md), [tests](docs/TESTING.md), [health access](docs/HEALTHKIT_SETUP.md), [Gemini](docs/GEMINI_SETUP.md)
- [Requirements](docs/PRODUCT_REQUIREMENTS.md), [traceability](docs/FEATURE_MATRIX.md), [architecture](docs/ARCHITECTURE.md), [decisions](docs/DECISIONS.md)
- [Design](docs/DESIGN_SYSTEM.md), [art and sound](docs/ASSET_MANIFEST.md), [financial calculations](docs/FINANCIAL_FORMULAS.md)
- [API](docs/API_DOCUMENTATION.md), [database](docs/DATABASE_SCHEMA.md), [offline sync](docs/OFFLINE_SYNC.md), [privacy](docs/PRIVACY_AND_SECURITY.md)
- [AI architecture](docs/AI_ARCHITECTURE.md), [prompts](docs/AI_PROMPTS.md), [Railway](docs/RAILWAY_DEPLOYMENT.md), [TestFlight](docs/TESTFLIGHT_SETUP.md), [next steps](docs/NEXT_STEPS.md)

No public API, production credentials, App Store products or distribution provisioning are included. Real Apple Health records and private journal entries belong on the device.
