# PostgreSQL data model

The [Prisma schema](../backend/prisma/schema.prisma) and [ordered SQL migrations](../backend/prisma/migrations/) are authoritative. Target PostgreSQL 17. Use the [backend guide](../backend/README.md) for new and existing local environments.

## Ownership and integrity

| Relation | Responsibility | Key constraints |
| --- | --- | --- |
| `users` | Identity, normalized email, Argon2id password hash, UTC terms and verification instants, IANA timezone, sync cursor | UUID primary key, unique email |
| `auth_sessions` | Device label, expiry and revocation | User foreign key, active session index |
| `refresh_tokens` | Single-use SHA-256 digests, consumption timestamp | Unique digest, cascading session reference |
| `auth_codes` | HMAC of a purpose-bound verification or recovery code, attempts, expiry | One row per user and purpose |
| `sync_records` | Current revision or empty tombstone for every business object | Unique owner and record UUID, unique owner and cursor, positive version, constrained kind |
| `sync_operations` | Committed operation fingerprint and acknowledged version | Unique owner and operation UUID, unique owner, record and version, composite owner and record reference |
| `audit_logs` | Version history, financial snapshots and refresh-reuse events | Owner, record and creation index |
| `ai_usage` | UTC request time, task, model, status, tokens and decimal USD reservation | Owner and creation index |
| `ai_daily_budgets` | Anonymous aggregate reservation in USD per UTC day | Unique day, nonnegative decimal |
| `market_data_cache` | Public ECB observations and provenance | Unique symbol, source and market date |
| `system_defaults` | Initial category names, privacy defaults and sync metadata | Unique key, insert only |

The schema shares one physical record table across domains to keep ownership, cursor allocation, optimistic concurrency and replay handling identical. Domain views select the current nondeleted rows. JSONB holds the original string fields. The writer additionally projects title, amount, currency and event instant into typed columns. Amounts use `NUMERIC(26,8)`, market rates use `NUMERIC(30,10)`, and currency codes are three uppercase letters. The application checks transaction account and destination references against the same owner's active accounts. Optional links such as category, tag and goal identifiers remain application-level references.

| Domain | SQL views |
| --- | --- |
| Identity | `devices`, `email_verification_codes`, `password_reset_codes`, `user_profiles`, `user_preferences` |
| Ledger | `financial_accounts`, `income_sources`, `salary_cycles`, `salary_deposits`, `transactions`, `transaction_entries`, `expense_categories`, `transaction_tags`, `transfers` |
| Planning | `budgets`, `budget_allocations`, `recurring_bills`, `recurring_subscriptions`, `savings_goals`, `goal_contributions`, `debts`, `debt_payments`, `receivables` |
| Research | `financial_snapshots`, `financial_score_history`, `investment_watchlists`, `financial_scenarios` |
| Productivity | `non_health_habits`, `habit_logs`, `tasks`, `task_lists`, `focus_sessions`, `reminder_settings`, `notification_preferences` |
| AI | `ai_conversations`, `ai_messages`, `ai_memories` |
| Deletions | `sync_tombstones` |

A salary, transfer or debt payment posted by iOS is a `transactions` record with its own type. The dedicated schedule and auxiliary collections do not create additional cash movements. Reports only consume posted transactions. Timestamps are stored as `timestamptz(3)`. Dates in JSON retain the original ISO 8601 offset. A market date is a calendar date.

## Write protocol and privacy

A transaction locks the authenticated user's row before checking operation fingerprints, comparing versions and incrementing the owner's cursor. The record, operation result and audit entry commit together. A later transaction cannot commit a higher cursor first. A pull reads the newest state per entity, so several intermediate revisions may collapse into one. Transfer activity uses a single object containing both endpoints. Separate pushes have separate commit boundaries. A single batch applies up to 50 ordered operations under one owner lock. A failed member rolls back the entire transaction. Active salary detection runs inside the same lock, including independently generated IDs.

Deletion writes an empty payload, clears projections and preserves the last version as a tombstone. A deliberate restore requires that tombstone version. Record, operation and audit rows currently persist for the account lifetime. Financial history survives individual record deletion. AI memory and conversation contents stay out of audit snapshots. Clearing memories writes individual tombstones. Account deletion checks the password and cascades through business records, usage, operations, authentication material and audit data. Public rate history and system defaults are independent. Backups require a separate retention policy at the hosting provider.

No attachment store or HealthKit table is provisioned. The API rejects unsupported kinds, known health fields and file keys. Clients remain responsible for keeping sensitive information out of arbitrary text. Raw health, wellness and habit logs stay on the current iOS device. The non-health habit endpoints are for future clients that separate productivity from wellness.

## Changes and verification

Run `npm run generate`, `npm run build`, `npm run migrate`, and `npm run seed` in `backend/`. Rerunning deploy and seed preserves existing rows. The authenticated `GET /api/v1/defaults` returns the configured defaults for client initialization. Create a new migration for any schema change. Update the kind allowlist and view definition together. Review SQL separately for views and check constraints because Prisma's drift comparison does not cover every PostgreSQL feature.

CI applies all migrations and the seed twice on a disposable database and runs `npx prisma migrate diff --from-config-datasource --to-schema prisma/schema.prisma --exit-code`. Test with concurrent writers before changing lock or cursor ordering. Production uses deploy migrations only.

## Restore rehearsal

Run `npm run test:restore` using the prerequisites in the [backend guide](../backend/README.md). The [script](../backend/scripts/rehearse-restore.mjs) initializes a private temporary PostgreSQL cluster with a random password and ephemeral loopback port. It ignores existing database URLs, runs all three migrations and seeds one empty database. It inserts synthetic active and deleted records, an operation and an audit entry, then archives that database with `pg_dump` in custom format. It restores to a second empty database in one transaction, compares ownership, precision, operations, audit rows, defaults, tombstones, domain views and migration metadata, checks Prisma status, stops only its own cluster and disposes of the temporary files. A successful local rehearsal cannot validate a hosted backup schedule, retention policy or provider recovery time.

The third migration adds the email-change code purpose, USD reservation fields and aggregate budget table. New PostgreSQL constraints protect profile ownership, valid transaction direction and amount, consented AI storage, score range, OTP attempts and nonnegative reservations. Constraints added with `NOT VALID` apply to new or changed rows while preserving preexisting history. Audit any historical exceptions before validating those constraints in a hosted rollout.
