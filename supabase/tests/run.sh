#!/usr/bin/env bash
# Applies every migration to a throwaway database, then runs the tests.
# Uses the usual PG* variables and needs a role that can create roles.
set -euo pipefail
cd "$(dirname "$0")"

db="foodapp_test_$$"
cleanup() {
  dropdb --if-exists "$db"
  psql -qd postgres -c 'drop role if exists anon' -c 'drop role if exists authenticated'
}
createdb "$db"
trap cleanup EXIT

for file in 00_supabase_stub.sql ../migrations/*.sql *_test.sql; do
  echo "== $file"
  psql -qAt -v ON_ERROR_STOP=1 -d "$db" -f "$file"
done
echo "All database tests passed."
