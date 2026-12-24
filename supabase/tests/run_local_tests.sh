#!/usr/bin/env bash
# Runs the migrations + security tests on a throwaway Postgres in Podman.
# Nothing is saved: the container is deleted at the end. Needs podman.
# Usage: bash supabase/tests/run_local_tests.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MIGRATIONS="${MIGRATIONS_DIR:-$HERE/../migrations}"   # override only for testing the tests
NAME="safelygo-pg-test-$$"
IMAGE="docker.io/library/postgres:17"

# Always remove only the container THIS script started.
cleanup() { podman rm -f "$NAME" >/dev/null 2>&1 || true; }
trap cleanup EXIT

podman run -d --rm --name "$NAME" -e POSTGRES_PASSWORD=test "$IMAGE" >/dev/null

# Wait until Postgres accepts connections (it restarts once during first start).
for _ in $(seq 1 60); do
  if podman exec "$NAME" psql -U postgres -tAc 'select 1' >/dev/null 2>&1; then
    sleep 1
    podman exec "$NAME" psql -U postgres -tAc 'select 1' >/dev/null 2>&1 && break
  fi
  sleep 1
done

psql_run() { podman exec -i "$NAME" psql -U postgres -v ON_ERROR_STOP=1 -q "$@"; }

echo "== shim (fake Supabase pieces) =="
psql_run < "$HERE/local_shim.sql"

for f in "$MIGRATIONS"/*.sql; do
  echo "== migration: $(basename "$f") =="
  psql_run < "$f"
done

echo "== security tests =="
psql_run < "$HERE/security_tests.sql" 2>&1
