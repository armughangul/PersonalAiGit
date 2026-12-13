#!/bin/sh
# Exercise the GitHub-linked service image against disposable private PostgreSQL.
set -eu
cd "$(dirname "$0")/.."
name="livora-check-$(openssl rand -hex 8)"
image="livora:$name"
cleanup() {
  docker rm -fv "$name-api" "$name-db" >/dev/null 2>&1 || true
  docker network rm "$name" >/dev/null 2>&1 || true
  docker image rm "$image" >/dev/null 2>&1 || true
}
trap cleanup EXIT
trap 'exit 1' INT TERM

docker build -t "$image" .
docker network create --internal "$name" >/dev/null
export POSTGRES_PASSWORD="$(openssl rand -hex 24)"
docker run -d --name "$name-db" --network "$name" --network-alias db \
  -e POSTGRES_PASSWORD -e POSTGRES_DB=livora_test postgres:17 >/dev/null
sql() {
  docker exec "$name-db" psql -U postgres -d livora_test -Atqc "$1"
}
attempt=0
until docker exec "$name-db" pg_isready -h 127.0.0.1 -U postgres -d livora_test >/dev/null; do
  attempt=$((attempt+1))
  [ "$attempt" -lt 45 ] || exit 1
  sleep 1
done

export DATABASE_URL="postgresql://postgres:$POSTGRES_PASSWORD@db:5432/livora_test"
export JWT_ACCESS_SECRET="$(openssl rand -hex 32)"
if output="$(docker run --rm --network "$name" -e DATABASE_URL -e JWT_ACCESS_SECRET "$image" 2>&1)"; then
  echo 'API accepted a missing refresh key' >&2
  exit 1
fi
printf '%s' "$output" | grep -q 'Invalid configuration for JWT_REFRESH_SECRET'
test "$(sql "SELECT count(*) FROM pg_tables WHERE schemaname='public'")" = 0
echo 'Missing secret rejected before migrations'

export JWT_REFRESH_SECRET="$(openssl rand -hex 32)"
docker run -d --name "$name-api" --network "$name" --network-alias api --memory=512m \
  -e DATABASE_URL -e JWT_ACCESS_SECRET -e JWT_REFRESH_SECRET \
  -e RAILWAY_ENVIRONMENT_ID=smoke -e PORT=8123 "$image" >/dev/null
verify() {
  # Reach the API from another container to catch loopback-only listeners.
  docker run --rm --network "$name" "$image" node -e '
    (async () => {
      for (let i = 0; i < 60; i++) {
        try {
          const response = await fetch("http://api:8123/api/v1/health/ready", {signal: AbortSignal.timeout(1500)});
          if (response.ok && (await response.json()).status === "ready") return;
        } catch {}
        await new Promise(resolve => setTimeout(resolve, 1000));
      }
      process.exitCode = 1;
    })()' || { docker logs "$name-api" >&2; exit 1; }
  test "$(sql 'SELECT count(*) FROM _prisma_migrations WHERE finished_at IS NOT NULL')" \
    -eq "$(find backend/prisma/migrations -name migration.sql | wc -l)"
  test "$(sql 'SELECT count(*) FROM system_defaults')" = 3
}
verify
echo 'Fresh PostgreSQL migration, defaults and HTTP readiness passed'
sql "UPDATE system_defaults SET value = jsonb_set(value, '{pageSize}', '37') WHERE key = 'sync'"
docker restart "$name-api" >/dev/null
verify
test "$(sql "SELECT value->>'pageSize' FROM system_defaults WHERE key = 'sync'")" = 37
echo 'Restart preserved the existing settings and migrations'
