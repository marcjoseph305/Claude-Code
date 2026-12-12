#!/usr/bin/env bash
# Runs the migration + RLS tests against a throwaway local Postgres (needs postgresql + postgis).
# Usage: ./supabase/tests/run_local.sh   (from skywrite/)
set -euo pipefail
cd "$(dirname "$0")/.."
DB=skywrite_test
psql -q -v ON_ERROR_STOP=1 -c "drop database if exists $DB" -c "create database $DB" postgres
psql -q -v ON_ERROR_STOP=1 -d $DB -f tests/00_local_supabase_stub.sql
for f in migrations/*.sql; do psql -q -v ON_ERROR_STOP=1 -d $DB -f "$f"; done
psql -q -v ON_ERROR_STOP=1 -d $DB -f tests/rls_test.sql
