# LIVORA HTTP API v1

All paths below follow `/api/v1`. The generated [local OpenAPI JSON](http://localhost:3000/api/v1/openapi.json) follows the actual NestJS routes. Use HTTPS in deployed environments. [Start the local server](../backend/README.md) before opening the schema. JSON bodies are limited to 64 KiB, except the 512 KiB sync batch. No multipart uploads are supported. Unknown input fields are rejected on strict DTOs.

Authenticated calls send `Authorization: Bearer <accessToken>`. The service derives ownership from the signed token and active session. Never send a target user ID to choose a different account. Successful mutations return HTTP 200. Timestamps are ISO 8601 with an offset. Use lowercase UUIDs, exact decimal strings and uppercase three-letter currency codes. Use a string for cursors to avoid JSON integer precision loss.

Each response carries `X-Request-Id`. A failed request returns `{ "statusCode": 409, "code": "CONFLICT", "message": "Version conflict. Pull changes before resolving.", "requestId": "…" }`. Handle 400 validation, 401 session or credential failure, 404 unavailable record, 409 concurrent change, 413 oversized body, 429 rate or usage limit, and 503 unavailable integration. The default in-process throttle is 240 requests per IP per handler per minute, reduced to ten on authentication and twenty on AI. Export is limited to three per minute. Retry transient failures with bounded backoff. Preserve offline operations on any failed attempt.

## Authentication and account controls

Use POST for the following routes. Acknowledgment means `{"ok":true}`. A session contains `userId`, `email`, `name`, `accessToken` and `refreshToken` as strings. Passwords have 10–128 characters. Codes are six-digit strings with leading zeroes preserved.

| Route | JSON request fields | Success |
| --- | --- | --- |
| `/auth/register` | name, email, password, termsAccepted set to true | Acknowledgment |
| `/auth/resend-otp` | email | Acknowledgment |
| `/auth/verify-email` | email, code, optional deviceName | Session |
| `/auth/login` | email, password, optional deviceName | Session |
| `/auth/refresh` | refreshToken | New session credentials |
| `/auth/forgot-password` | email | Generic acknowledgment |
| `/auth/reset-password` | email, code, newPassword | Acknowledgment and all sessions revoked |
| `/auth/change-password` | currentPassword, newPassword, bearer required | Acknowledgment and all sessions revoked |
| `/auth/logout` | Bearer only | Current session revoked |
| `/auth/logout-all` | Bearer only | All sessions revoked |

Access tokens last 15 minutes. The refresh family expires 30 days after login. Refresh once per session at a time and atomically replace both tokens. Replaying a used refresh token revokes its entire device session. If a refresh result was irrecoverably lost, sign in again. See [email setup](EMAIL_SETUP.md) for verification and recovery limits.

| Authenticated operation | Behavior |
| --- | --- |
| `GET /auth/sessions` | Array of active sessions with id, deviceName, createdAt, current |
| `DELETE /auth/sessions/{id}` | Revoke one owned session |
| `GET /users/me` | userId, name, email, timezone |
| `PATCH /users/me` | Accept name and/or IANA timezone |
| `POST /users/me/change-email` | Current bearer, email and currentPassword. Sends a verification code to the new email. |
| `POST /users/me/verify-email-change` | Same bearer, email and code. Returns a fresh session and revokes old sessions. |
| `GET /users/me/export` | JSON snapshot with profile, synchronized records, session metadata, audit history and usage. No tokens, code digests or password hashes. |
| `DELETE /users/me` | Supply `{"password":"…"}` for permanent account deletion |
| `GET /defaults` | Seeded category, privacy and sync defaults |

## Offline protocol

Create each operation UUID once. Retry the same immutable body until acknowledged. A single `POST /sync/push` request looks like this.

```json
{
  "operationId": "22aecee3-ae2f-4334-8e95-78e06b899394",
  "recordId": "1c875cc5-d72c-43b9-a62e-5ea4ed8d13ee",
  "kind": "transactions",
  "baseVersion": 0,
  "deleted": false,
  "data": {
    "title": "Lunch",
    "amount": "2500.00",
    "currency": "PKR",
    "type": "expense",
    "category": "Food",
    "date": "2026-07-01T13:00:00+05:00"
  }
}
```

The acknowledgment is `{"version":1}`. Create at version zero. Replace the full dictionary or delete using the acknowledged version as the next base. Deletions send an empty dictionary. Repeating a successful operation yields its original version. A reused UUID with altered contents or a stale base yields 409. Pull the remote revision, retain the local candidate, and require a user choice before sending a fresh operation against the remote version. A deleted record can be restored explicitly against its tombstone version.

`GET /sync/status` returns the current owner cursor. Bootstrap with `GET /sync/pull?cursor=0&limit=100`. Persist the returned cursor only after writing the page locally. Continue while `hasMore` is true. Limit ranges from 1 to 200. Pages return the latest state per record, ordered by owner cursor. The server can collapse intermediate revisions.

```json
{
  "cursor": "2",
  "hasMore": false,
  "records": [
    {
      "recordId": "1c875cc5-d72c-43b9-a62e-5ea4ed8d13ee",
      "kind": "transactions",
      "version": 2,
      "deleted": true,
      "data": {}
    }
  ]
}
```

### Related writes and salary duplicates

`POST /sync/batch` takes `{"mutations":[…]}` with one to fifty ordinary push bodies. Operation IDs must be distinct within the group. The server processes them in order, so create parent accounts first. Success returns `{"versions":[1,1]}` for two new records. A failure rolls back every new change, operation, audit row and cursor increment. Repeat the original immutable batch after an interrupted response. Previously accepted operation IDs return their original versions. Preserve the entire group for review after a conflict.

Salary deposits are checked against active transactions of the same owner and currency. A trimmed case-insensitive bank reference identifies a deposit across devices. With no reference, the fallback groups by account or unassigned cash, exact amount, and local pay date. Supply `payDayKey` as YYYY-MM-DD for timezone stability. Otherwise the server derives the date from the profile timezone. A duplicate returns HTTP 409 with code `DUPLICATE_SALARY`, incoming `recordId` and `existingRecordId`. Pull and reconcile the original before dropping or amending the queued deposit. Use different verified references to distinguish genuinely separate deposits with the same day and amount.

## Resource operations

Each kind has a collection path `/{kind}` and an item path `/{kind}/{recordId}`. All require a bearer token.

| Method | Body or query | Result |
| --- | --- | --- |
| GET collection | cursor, limit, optional q for case-insensitive title search, currency, from inclusive, to exclusive | Page of active records |
| GET item | UUID in path | Current record or 404 |
| POST collection | operationId, recordId, data | Version acknowledgment |
| PATCH item | operationId, baseVersion, data | Full replacement and version acknowledgment |
| DELETE item | operationId, baseVersion | Tombstone version acknowledgment |

Supported kinds include the following.

- Identity and settings use `profiles`, `preferences`, `reminder-settings`, `notification-preferences`.
- Ledger and plans use `accounts`, `transactions`, `transaction-entries`, `transaction-tags`, `transfers`, `incomes`, `salaries`, `salary-cycles`, `categories`, `budgets`, `budget-allocations`, `recurring-bills`, `subscriptions`, `savings-goals`, `goal-contributions`, `debts`, `debt-payments`, `receivables`.
- Reports and research use `financial-snapshots`, `financial-score-history`, `investment-watchlists`, `financial-scenarios`.
- Productivity uses `tasks`, `task-lists`, `focus-sessions`, `habits`, `habit-logs`. Health and wellness are excluded.
- Opt-in AI persistence uses `ai-conversations`, `ai-messages`, `ai-memories` with `data.consent` equal to the string `"true"` on writes. Deletion needs no renewed consent.

Each dictionary holds up to 64 string fields of 4,096 characters each within the overall body cap. Profiles use the signed-in user UUID as recordId. Common fields are title, notes, amount, currency, type, category, date, account and destination. Financial entries require amount. Transactions also require date and a supported type from `salary`, `income`, `expense`, `transfer`, `refund`, `adjustment`, `contribution`, `repayment`, `collection`, `borrow`, or `lend`. Only adjustments allow nonpositive transaction amounts. Account references must be active owned UUIDs. Omit an endpoint for unassigned cash. Transfers require two different endpoints. Send referenced accounts before dependent transactions.

## Reports and ELIO

Authenticated analytics routes accept optional `currency`, `from`, `to` query parameters. Default to a trailing 30-day window with an equal prior interval and the profile currency. Supply explicit local calendar boundaries for month or salary-cycle reports. Future entries are excluded. The API returns monetary strings to two decimals with half-even rounding. Undefined percentage changes are null.

| GET route | Result |
| --- | --- |
| `/analytics/overview` | Totals, savings rate and categories |
| `/analytics/spending` | Net spending by category |
| `/analytics/comparison` | Current and previous totals, amounts and percentage changes |
| `/analytics/savings` | Surplus and comparison |
| `/analytics/financial-score` | Versioned cash-flow indicator based on progress toward a 20% surplus. The native app calculates the broader multi-factor score. |

`POST /analytics/financial-score` computes the native `wellness-v1` aggregate from six privacy-preserving fractions. Send `{"components":{"saving":"0.875","budgets":"1","emergency":"0.6","debt":null,"bills":"0.25","goals":"0.1"}}` for a result of `{"score":68,"version":"wellness-v1"}`. Corresponding weights are 25, 20, 20, 15, 10 and 10. Values are clamped to the unit interval, missing components are excluded and the remaining weights normalized. Round half to even. All-null input yields null. Synchronize measured snapshots as `financial-score-history` with version, currency, date, integer amount and measured fractions only. The API recomputes and checks the supplied score. Scenario records require a title, date, currency, decimal amount and positive horizon in months.

AI operations require authentication. Only chat and extraction invoke Gemini. See [AI architecture](AI_ARCHITECTURE.md).

| Operation | Body or behavior |
| --- | --- |
| `POST /ai/chat` | message, consent set to Boolean true, optional language, includeFinancialSummary and memoryIds. Returns reply. |
| `POST /ai/extract-expenses` | message containing OCR text, consent set to Boolean true, optional language. Returns expenses for confirmation. |
| `POST /ai/analyze-spending` | Report parameters in a JSON object. Returns comparison data. |
| `POST /ai/affordability` | currency, remaining, unpaidBills, protectedSavings, optional purchase as strings and remainingDays as positive integer. Returns available, dailyAllowance, afterPurchase, dailyAfterPurchase, withinAvailable. |
| `POST /ai/budget-recommendation` | Report parameters in JSON. Illustrative 20% savings target and category allocations. |
| `POST /ai/daily-briefing` | Report parameters in JSON. Defaults to trailing 24 hours, pending dated tasks and up to five recorded upcoming bill dates. Native logic expands repeating schedules. |
| `POST /ai/investment-research` | currency. Returns symbol, quote, source, currency, assumptions, history and freshness. Quote can be null. |
| `/ai/memory` | Alias of the ai-memories collection. DELETE on the collection clears all current memories. |
| `GET /ai/usage` | UTC day, request count, tokens including reservations and configured limits |

## Public infrastructure

`GET /health` is liveness. `GET /health/ready` verifies database connectivity and the migrated users table. `GET /openapi.json` exposes the route specification.

## Client generation

In `backend/` run `npm run clients` after dependency installation and Prisma generation. The offline generator reads the actual application route graph, validates it, and creates `dist/clients/openapi.json`, `dist/clients/livora.ts` and `dist/clients/Livora.kt`. Generated files are disposable and excluded from Git. The TypeScript transport accepts method, relative path, body and authentication requirement and returns the requested response type. The Kotlin suspending transport accepts method, path, optional JSON text and authentication requirement and returns JSON text. Consumers supply secure transport, authentication, token refresh and cancellation. Neither binding includes credentials or a target host. The Kotlin generator emits JVM-compatible route bindings and leaves model serialization to the caller. A Kotlin compiler is required to validate those bindings in a target project.

The [domain schemas](../backend/src/synchronization/contracts.ts) constrain each kind's recognized fields and appear in its REST write contracts. Extra text fields remain available for client compatibility. Linked transaction tags, entries, budget allocations, goal contributions, debt payments and habit logs require an active parent of the matching kind under the same owner. Accounts and linked activity must agree on currency when both supply it.
