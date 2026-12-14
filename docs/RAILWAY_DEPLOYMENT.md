# Railway deployment

## GitHub-connected service

[Railway autodeploys](https://docs.railway.com/deployments/github-autodeploys) run when a commit reaches the connected branch on GitHub. A local commit stays on your Mac. The [backend](../infrastructure/github-actions/backend.yml) and [iOS](../infrastructure/github-actions/ios.yml) workflows are inactive templates. Run the local checks below before pushing. The Railway connection handles the upload without a GitHub `RAILWAY_TOKEN`.

### Before the first push

1. Check the connected branch and environment. Use staging first. Review resource costs, backup retention and access before provisioning hosted resources. Use a dedicated, empty LIVORA database for the first deployment. Never point this service at a shared application schema.
2. In the API service keep **Root Directory** at the repository root (`/` or blank). Leave build, pre-deploy and start overrides empty. Railway [detects the Dockerfile](https://docs.railway.com/builds/dockerfiles) at that root. Selecting `/backend` excludes it. Start with one replica because the IP rate limiter is in memory.
3. Open the existing API project. In the same project and environment add or select [PostgreSQL](https://docs.railway.com/databases/postgresql). Keep the database private. Set the following variables on the **API service**. Do not copy your local .env.

| API variable | Value |
| --- | --- |
| `DATABASE_URL` | `${{Postgres.DATABASE_URL}}` for a service named `Postgres`. Use Railway's reference picker if named differently. |
| `JWT_ACCESS_SECRET` | One fresh random secret. Run `openssl rand -hex 32` locally and seal the value in Railway. |
| `JWT_REFRESH_SECRET` | Run the same command again for a different secret. Keep both values stable across deploys. |
| `NODE_ENV` | Defaults to `production` in the image. Set `staging` in a staging environment. |

4. Set [Healthcheck Path](https://docs.railway.com/deployments/healthchecks) to `/api/v1/health/ready`. Allow at least 90 seconds for startup. Railway supplies `PORT`. Leave **Wait for CI** off while GitHub Actions templates are inactive. Optional watch paths are `/backend/**`, `/Dockerfile` and `/.dockerignore`.
5. For account verification and recovery, set `EMAIL_PROVIDER=resend`, `EMAIL_FROM` and sealed `RESEND_API_KEY` per [email setup](EMAIL_SETUP.md). Without these, the API can become ready while email-dependent requests fail. Local delivery is disabled in hosted environments.
6. For optional cloud AI, rotate previously shared keys and set sealed `GEMINI_API_KEY` and `GEMINI_TEXT_MODEL`. Review limits in [Gemini setup](GEMINI_SETUP.md). Set `MARKET_DATA_PROVIDER=ecb` for the public daily exchange-rate source. Leave CORS origins blank unless needed by a browser client.
7. Include new files in the commit, including the root [Dockerfile](../Dockerfile), [.dockerignore](../.dockerignore), [startup script](../backend/scripts/railway-start.sh), backend source, lockfile, migrations, tests and workflow templates. Review staged files before pushing. Keep private credentials and local databases out of Git.

### Verify and recover

Run `sh infrastructure/test-railway.sh` at the repository root with Docker running. It builds the release image and checks a missing secret, a new database, an HTTP request on a custom port and a restart using the same database. Test containers and their database are disposable. The optional backend template also checks types, lint, unit and HTTP tests, migration drift and seed idempotency.

The image builds the API with Node 24 without connecting to PostgreSQL. At startup it checks the runtime environment, applies pending Prisma migrations, inserts missing defaults and starts Node as an unprivileged user. A failure stops startup. Keep migrations backwards compatible with the previous release and review every new SQL file before pushing. Recover by restoring a compatible service build and repairing the schema forward. Never reset production data to fix a failed deploy.

Once healthy, generate an HTTPS domain for the API under Networking. Confirm `GET https://YOUR-DOMAIN/api/v1/health/ready` returns HTTP 200 and `{"status":"ready"}`. Test registration and email delivery with an authorized staging mailbox. Use the HTTPS origin without `/api/v1` as the iPhone build's `API_BASE_URL`. The Release configuration in [project.yml](../apps/ios/project.yml) uses the verified production origin. Debug uses the production origin on physical iPhones and localhost in the simulator. Staging retains a placeholder. A new endpoint requires a rebuild.

If startup reports `Invalid configuration for DATABASE_URL`, check that the database and API are both visible on the same Railway canvas. References to databases in a different project cannot resolve privately. After provisioning, bind the API variable again with the private reference picker and deploy the staged change. This deployment uses `${{Postgres.DATABASE_URL}}?schema=public` for the default Prisma schema. Keep the database private and leave JWT keys unchanged.

## Alternative for a separate CLI-managed project

To activate GitHub Actions later, use a workflow-authorized account and copy the desired templates into `.github/workflows/`. Keep `RAILWAY_MANUAL_DEPLOY` unset for the connected project. Applying the [TypeScript infrastructure definition](../.railway/railway.ts) can change the entire project graph. It is only intended for a separate CLI-managed project. For that alternative only, set the GitHub repository variable `RAILWAY_MANUAL_DEPLOY=true` to enable the manual job. See [Railway IaC](https://docs.railway.com/infrastructure-as-code).

### One-time authorization

1. Confirm billing authorization before provisioning any hosted resources. In Railway create or select a dedicated project and independent `staging` and `production` environments. Review backups, region, account access and retention. Start with empty environments. An existing environment requires a reconciliation review because a full IaC definition owns the project graph.
2. Create a separate [project token](https://docs.railway.com/integrations/api) scoped to each Railway environment. Keep each token in the corresponding GitHub Actions environment secret named `RAILWAY_TOKEN`. The token determines the actual target. Verify that each token belongs to the intended project and environment before use.
3. In GitHub configure protected environments named `staging` and `production`. Restrict deployments to the protected main branch, require reviewers for production and limit who may approve. Enable Actions for this repository. The workflow requires read access to repository contents.
4. Use the workflow as the sole uploader for this separate project. The definition creates a private database and distinct sealed JWT secrets. It builds the backend using Railpack and runs migrations and seed during pre-deploy. Configure email and optional providers separately.

### Safe release sequence

Go to **Actions → Backend → Run workflow**, select main and the desired environment. Start with staging. Select exactly one operation per run.

| Operation | Effect |
| --- | --- |
| `plan` | Installs pinned SDK dependencies and CLI, runs the local checks and previews the redacted infrastructure delta. |
| `apply` | Creates a fresh plan on the selected commit and applies the pinned file in that same run. Destructive approvals are omitted. Infrastructure changes can trigger service restarts. |
| `deploy` | Requires a clean infrastructure plan, uploads only `backend/`, waits for deployment, ensures an API domain exists and verifies HTTPS readiness. |

Review the plan before authorizing apply. The separate preview run is advisory. The apply run makes its own fresh plan. Keep the same reviewed commit selected. Changes to live state can invalidate the pinned plan. If the CLI reports removal, unexpected resources, drift or refused destructive changes, stop and reconcile the configuration manually. Never use a destructive override, a migration reset or a volume deletion as a deployment fix.

On first setup run plan, approve apply, wait for PostgreSQL to be available, configure service variables and then approve deploy. On subsequent code-only releases deploy after the checks pass. The workflow uses [railway up](https://docs.railway.com/cli/up) with the backend as archive root, followed by [railway domain](https://docs.railway.com/cli/domain) for a generated HTTPS domain. The API URL appears in the workflow summary after a successful probe. Set the iOS public API origin to that hostname, with HTTPS and without `/api/v1`. The client adds the version prefix.
