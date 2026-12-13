# ELIO processing boundaries

| Request | Processing | Information leaving the device |
| --- | --- | --- |
| Balance, commitments, daily spending, savings and goal questions | Local Swift ledger and deterministic intent rules | No AI request |
| Simple categorization and OCR | Device rules, eligible system features and Vision | No receipt image upload |
| Cloud chat | Authenticated NestJS controller, AIOrchestrator, GeminiService and response validation | Typed message and language, with optional explicitly requested summary or selected memories |
| Structured expense extraction | Authenticated, consented OCR text to Gemini, followed by amount validation | Only text supplied in that request and language |
| Budget, affordability and analytics endpoints | Decimal arithmetic in the API | Explicit inputs or previously synchronized financial records. These routes never call a model. |
| Exchange-rate research | InvestmentResearchService, optional ECBProvider, dated PostgreSQL cache | The server fetches a fixed public daily XML file. No account identifiers reach the ECB. |
| Memory, history and voice | Local by default, separate opt-in sync | Only records submitted with storage consent. HealthKit, biometric data, audio, images and attachments are excluded from the sync contract. |

See [iOS ELIO](../apps/ios/LIVORA/Features/Elio.swift), the [cloud controller](../backend/src/ai/controller.ts), [Gemini integration](../backend/src/ai/gemini.ts), [financial calculations](../backend/src/analytics/finance.ts), [exchange-rate provider](../backend/src/ai/investments.ts) and [prompt policy](AI_PROMPTS.md).

## Authorization and minimization

The API validates the access token and live device session before provider access. Every chat or extraction call must carry the JSON Boolean `consent: true`. Cloud processing, memory persistence and conversation persistence are separate controls. With default inputs, the model receives no synchronized records. The client can additionally request trailing 30-day financial totals using `includeFinancialSummary` or select up to five memory UUIDs in `memoryIds`. The server queries only the current owner's active approved memories and limits each excerpt to 240 characters. Native chat sends the typed message, language and consent flag. Separate toggles authorize the financial summary and up to five synced memories. Both are off by default.

Memory CRUD uses the same record service and version checks as ordinary sync. Clearing memory replaces each active memory with a tombstone. Disabling sync stops prospective uploads. Use deletion to remove already synchronized content. Provider retention is outside the database deletion boundary and must be reviewed before deployment.

## Mutations and model limits

Gemini has no tools, SQL access or mutation credentials. The backend returns prose or structured expense candidates marked for confirmation. A proposed action must pass the native review flow before a repository mutation can enter sync. Recording an expense is a separate authorized write with its own operation UUID. OCR text remains untrusted even when extracted locally. No external link, payment, investment, money transfer or shell command executes from model text.

The cloud service bounds the request to 5,000 UTF-8 bytes after context assembly. The JSON message field has a separate 4,000-character limit. A request can generate at most 1,024 output tokens. The server reserves 8,192 tokens per attempt while holding the owner's database row lock. On success, actual reported usage replaces that reservation. Failed or interrupted attempts retain the reservation for the UTC day. Retry once after 300 ms for provider 429 or 5xx. Each attempt has a separate usage row. Client disconnect or a 14-second deadline cancels provider work. Context overflow, exhausted budget, rejected output or unavailable provider produces an explicit error.

Optional [USD admission ceilings](GEMINI_SETUP.md#optional-usd-admission-limits) use a configured conservative rate, owner-level checks and an atomic project-day reservation. The estimate cannot account for changing model prices, unpriced provider charges or billing delays. Set a provider-side cap as well. The one-replica API also limits AI requests per IP. Tests cover concurrent admission, cross-owner memory exclusion, missing consent and fabricated output.

## Research limits

Set `MARKET_DATA_PROVIDER=ecb` for the [European Central Bank daily reference feed](https://www.ecb.europa.eu/stats/policy_and_exchange_rates/euro_reference_exchange_rates/html/index.en.html). The API returns currency units per EUR, source, assumptions, market date, retrieval time and freshness. It reads up to 90 stored observations. It marks cached observations explicitly and never reports a tradable price. New observations accumulate on demand. Unsupported currencies, including PKR when absent from the feed, remain unavailable. A failed provider read can return a dated cached observation. There is no automated trade execution, securities recommendation or live exchange feed.
