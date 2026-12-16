#!/bin/sh
# Applies the migrations to a throwaway local Postgres (docker image postgres:17) with stub
# Supabase auth objects, then runs the scenario tests. Nothing is sent anywhere.
set -eu
cd "$(dirname "$0")/.."
NAME=bodh-sql-test-$$
docker run -d --rm --name "$NAME" -e POSTGRES_PASSWORD=local -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17 >/dev/null
trap 'docker stop "$NAME" >/dev/null' EXIT
until docker exec "$NAME" pg_isready -U postgres -q; do sleep 1; done
sleep 1
run() { docker exec -i "$NAME" psql -v ON_ERROR_STOP=1 -q -U postgres -d postgres "$@"; }
run < tests/local_stub.sql
for f in migrations/*.sql; do echo "applying $f"; run < "$f"; done
run < tests/scenarios.sql
