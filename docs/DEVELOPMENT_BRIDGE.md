# Temporary iPhone HTTPS bridge

The [development bridge](../infrastructure/bridge.mjs) is an optional, short-lived connection for a debug iPhone and a Mac on a trusted private network. Use synthetic data. Never use this with a production database, share its private configuration, install its certificate as a trusted root or expose its port through a router or public tunnel.

1. Run the current migrated [development backend](../backend/README.md) on the Mac with `NODE_ENV=development`, `EMAIL_PROVIDER=local` and port 3000. The upstream server stays bound to `127.0.0.1`. The server rejects lab requests in other environments or mail modes.
2. Choose the private IPv4 address assigned to that Mac's intended LAN interface. An example Wi-Fi lookup is `ipconfig getifaddr en0`. Confirm that it identifies the trusted local network. Use Node 24 and OpenSSL supporting `req -addext`.
3. From the repository root run `node infrastructure/bridge.mjs --ip <private-address> --port 3443`. Only an explicitly named RFC 1918 address on a local interface is permitted. A permission prompt may appear for incoming connections.
4. The bridge creates `.local/bridge.json` in the repository root with mode 0600. Read this file directly from the local debug launch tool. Never print its contents or pass the JSON through a shared scheme. It contains the HTTPS `origin`, a `pin` equal to standard base64 of the SHA-256 digest of the DER leaf certificate, and the random `token`. The debug client must verify the exact host, port and pin and supply the unmodified token as the `X-Livora-Lab` header. Normal account authentication still uses the separate Authorization header.
5. Stop with Control-C. Automatic shutdown occurs after one hour. Graceful shutdown removes the temporary certificate, private key and bridge configuration. After a crash, verify that no bridge is active and discard the stale configuration and corresponding `.local/lab-*` directory before restarting. A new session generates a fresh pin and credential. Remove any debug launch settings after the test.

The proxy accepts only listed API paths and HTTP methods. It rejects traversal and AI routes, forwards only selected headers, strips the bridge token and marks the request for local-only server checks. Email delivery remains in the private outbox. The proxy never logs requests, credentials or bodies. Authentication traffic is still sensitive, and the chosen port is reachable by peers on that interface.

Run `node --test infrastructure/bridge.test.mjs` from the repository root. This test creates its own temporary certificate, mock upstream and loopback listener, checks authentication, pin, denied routes, stripped headers and cleanup, and then exits. LAN discovery, iPhone connectivity and hardware certificate handling require separate authorized verification.

## Launch this checkout

Once the development server and bridge are running, use an unlocked, paired development iPhone and a team that can sign HealthKit, data protection and shared Keychain capabilities. From the repository root run the following, replacing the values with the device identifier and team shown in Xcode.

```sh
DEVICE_ID='<paired iPhone identifier>' DEVELOPMENT_TEAM='<personal team ID>' USE_LAB=1 VERIFY_DEMO=1 infrastructure/run-iphone.sh
```

The launcher installs the local signed app. It passes the temporary bridge configuration through a one-process devicectl environment. The device needs to reach the Mac on the same network. Approve Local Network access on the iPhone to test connectivity. Leaving the demo and signing in uses the development mailbox. The server key is never passed to iOS. The independent Mac test `infrastructure/test-swift-api.sh --bridge` verifies Swift TLS trust, authentication, OTP delivery, verified email change, a replayed atomic batch and cleanup with a temporary account.

With VERIFY_DEMO=1 a debug-only, demo-only diagnostic writes a small dictionary of booleans to Library/Caches/livora-checks.json inside LIVORA. Read just that file via devicectl. It covers a disposable SwiftData save and reload, shared glance readback, Vision OCR of synthetic text, framework availability and the pinned readiness check. It does not open the camera, prompt for biometrics, request health access or log account data. Omit VERIFY_DEMO for a normal launch. If the process exits, use the launcher again to reconnect. Normal home screen launches after process termination return to the Railway API. The app keeps local test credentials separate from hosted sessions.
