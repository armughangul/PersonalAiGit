# LIVORA API

Node 24, NestJS, Prisma and PostgreSQL 17. Run commands from `backend/`.

## Existing development instance

If this workspace already has private `.env` and `.local/` files, keep those. On the original Mac a native PostgreSQL cluster listens on loopback port 55437. Check or restart it with the following commands. The start command applies only when the server is stopped.

```sh
.local/pg/bin/pg_ctl -D .local/data status
.local/pg/bin/pg_ctl -D .local/data -l .local/postgres.log -w start
```

Use `.local/pg/bin/pg_ctl -D .local/data -m fast -w stop` after closing API clients to stop this development cluster. Binaries, data, and credentials are local to this machine.

## Clean checkout with Docker Compose

Start Docker. Use an unused loopback port 55437 and a fresh directory without a local configuration. The configure command writes private random keys and separate development and test connection URLs. It refuses to overwrite existing files.

```sh
npm ci
npm run configure
docker compose up -d --wait postgres
docker compose exec -T postgres createdb -U livora livora_test
```

Create the test database only once. Stop the Compose instance with `docker compose stop`. Keep its volume. To use your own PostgreSQL instance, copy `.env.example` to `.env` privately and set the database URL plus two distinct random JWT secrets of at least 32 characters. Set `NODE_ENV=test` and a separate local `DATABASE_URL` ending in `_test` in `.local/test.env`. Never point tests at customer data.

## Build and run

```sh
npm run generate
npm run build
npm run migrate
npm run seed
npm start
```

Default routes include [readiness](http://localhost:3000/api/v1/health/ready) and [OpenAPI JSON](http://localhost:3000/api/v1/openapi.json). The development mail sink writes to a private outbox. See [email setup](../docs/EMAIL_SETUP.md). Only use synthetic accounts and records locally. Development and test bind to loopback. Staging and production bind to all interfaces for Railway compatibility. Keep it behind a firewall and use HTTPS outside a local simulator.

## Verify

```sh
npm run typecheck
npm run lint
npm test
npm run migrate:test
npm run test:e2e
```

The E2E runner refuses nonlocal databases and databases without a `_test` suffix. A pre-existing shell environment takes precedence over Node's env file. Unset conflicting `DATABASE_URL` and `NODE_ENV` variables before running these commands. HTTP tests run in process and replace email and Gemini with controlled test doubles. See [API contracts](../docs/API_DOCUMENTATION.md), [schema](../docs/DATABASE_SCHEMA.md) and [Railway deployment](../docs/RAILWAY_DEPLOYMENT.md).

## Additional verification

- `npm run clients` exports the validated OpenAPI document and TypeScript and Kotlin client bindings to ignored `dist/clients/`. TypeScript is checked automatically. See the [contracts](../docs/API_DOCUMENTATION.md).
- `npm run test:restore` needs Node 24.6 or later and compatible PostgreSQL tools `initdb`, `pg_ctl`, `pg_dump`, `pg_restore` on PATH. On the original Mac run `PATH="$PWD/.local/pg/bin:/opt/homebrew/opt/libpq/bin:$PATH" npm run test:restore`. It uses an independent temporary loopback cluster and synthetic records. See [restore checks](../docs/DATABASE_SCHEMA.md).
- `node --test ../infrastructure/bridge.test.mjs` tests a [temporary development HTTPS endpoint](../docs/DEVELOPMENT_BRIDGE.md) on loopback only. A LAN listener is a separate, manual operation.
