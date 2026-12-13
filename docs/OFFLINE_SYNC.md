# Offline synchronization

Email authentication requires a network connection. After authentication, a Keychain session identifies a directory under Application Support/LIVORA. A model container holds the current owner's records. A separate private snapshot holds life data. The demo uses a disjoint local workspace. The app excludes the directory from backup and applies file protection. Reinstalling can lose device-only records and unsent changes.

## Writes and recovery

1. A native editor validates the draft and generates a UUID. Workspace.apply changes a local copy. Only synchronized kinds produce a Mutation. Fields containing attachment paths are removed. For changes to the same record, baseVersion increments with the pending queue length.
2. Repository.write commits the general snapshot, private snapshot and pending queue in one SwiftData save. The Store publishes the copy after success. The queue survives process termination.
3. A foreground task pushes individual edits or a linked batch of up to 50 mutations. It retries interrupted requests with their original operation ID. Acknowledgments remove the operation and persist the version. The server deduplicates by authenticated owner and operation ID. A repeated ID with different contents is a conflict.
4. The pull path pages from an owner cursor. Each page and the next cursor are persisted together. A newer server value for a pending record is retained as a conflict. Other IDs continue to sync. A tombstone removes a clean local row and keeps the latest version so older data cannot resurrect it.
5. In Settings → Sync and conflicts compare each field. Using the server discards the local pending edit for that ID. Keeping this device queues the selected version against the last seen server version. Another concurrent write can cause another conflict. There is no automatic winner for competing financial edits.
6. A single token refresh is shared between concurrent requests. A rejected session leads to sign-in. Local unsent work stays in the original owner directory. The network monitor, foreground transitions, manual sync and eligible background refresh retry work. Transient retries back off up to 120 seconds. Background timing is best effort.

## Limits

Edits grouped by saveAll are persisted with their operation group and sent as a single database transaction. Conflicts pause dependent operations until reviewed. A workflow using separate save calls can still become visible in stages. The server can identify salary duplicates by a shared reference or matching day, amount, currency and account. A duplicate is held for review before discarding the local copy. Separate offline manual entries with different UUIDs can represent the same real-world payment. Review suggested duplicates and statement identifiers. A permanently invalid payload can require repair before that record can progress. The current pull protocol returns the latest state of each changed record. The audit trail is server-side. Offline lockout cannot instantly follow remote revocation until the client reconnects. See [API contracts](API_DOCUMENTATION.md) and [verification](TESTING.md).
