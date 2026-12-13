# Architecture

The iPhone app uses SwiftUI scenes and Observation. A main-actor Store exposes workspace state, presentation routes and sync state through SwiftUI environment injection. Smaller views keep their editable drafts separate until Save. Ledger and FinancialReport are pure value types. Some feature views still contain orchestration and validation, so further separation into screen view models is pending.

| Boundary | Responsibility |
| --- | --- |
| Application/Livora.swift | Launch, lock curtain, scene changes, notification routing, app refresh, tab and sheet destinations |
| Core/Entry.swift | Stable record ID, resource name and string fields with typed decimal and date accessors |
| Core/Repository.swift | SwiftData container per owner, protected local snapshots, pending operations, versions, conflict state |
| Core/Network.swift | Keychain, ephemeral URLSession, typed responses, coalesced refresh and one authorized replay |
| Finance | Ledger, schedules, reports, purchase scenarios, research providers, validation and editing |
| Life | HealthKit, local wellness, journal, habits, planner, alerts, timestamp-based focus sessions |
| Services | ELIO routing, audio synthesis, haptics, intent routing and watch/widget publishing |
| Shared | Focus ActivityAttributes and privacy-filtered summary model for extensions |
| backend/src | Nest controllers, authentication and owner-scoped transactions, deterministic reports, AI policy, provider adapters |
| backend/prisma | Schema, forward SQL migrations and owner-scoped record projections |
| Dockerfile and backend/scripts/railway-start.sh | GitHub-linked Railway build, environment validation, migrations, seed and API startup |
| .railway and infrastructure/github-actions | Inactive templates for CI checks and optional CLI-managed deployment for a separate project |

## Runtime path

A confirmed edit updates an in-memory copy. A SwiftData save commits the record and queued operation together before observable state changes. Each authenticated sync call uses the same stable operation ID until acknowledged. The server authenticates the principal, validates the body, serializes mutations per owner and commits the operation, version, audit and new cursor in one transaction. The iPhone replays an incremental pull. See [conflict handling](OFFLINE_SYNC.md).

ELIO handles calculations locally. Native Vision processes images without a provider request. Gemini can provide an explanation through the authenticated service with consent. The model cannot change the ledger. A proposed action opens a native editor. The assistant reports a save only if the entry exists on dismissal. The [privacy boundary](PRIVACY_AND_SECURITY.md) also applies to exports, shared containers and notifications.

The backend is independent of Apple identifiers and devices. Additional clients can use the same versioned REST resources, ISO instants, decimal strings, OAuth-independent email sessions and sync protocol. The client currently uses a shared record envelope rather than a generated SDK per resource. Treat payload validation and compatibility tests as release gates.
