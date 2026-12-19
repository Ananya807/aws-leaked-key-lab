#!/usr/bin/env bash
# Run Athena from the terminal and print results as a table.
#   bash scripts/05_athena.sh setup                               create database + table
#   bash scripts/05_athena.sh queries/02_detect_recon_burst.sql   run a query file
source "$(dirname "$0")/common.sh"
KEY_ID="$(cat "$HERE/.leaked_key_id" 2>/dev/null || true)"

run_sql() {
  local qid state
  qid=$(admin athena start-query-execution --work-group primary --query-string "$1" \
        --result-configuration "OutputLocation=s3://$ATHENA_BUCKET/" --query QueryExecutionId --output text)
  while :; do
    state=$(admin athena get-query-execution --query-execution-id "$qid" --query QueryExecution.Status.State --output text)
    case "$state" in SUCCEEDED|FAILED|CANCELLED) break;; esac
    sleep 2
  done
  if [ "$state" != "SUCCEEDED" ]; then
    echo "Query $state:"; admin athena get-query-execution --query-execution-id "$qid" \
      --query QueryExecution.Status.StateChangeReason --output text; return 1
  fi
  admin athena get-query-results --query-execution-id "$qid" --output json | python3 -c '
import json, sys
rows = json.load(sys.stdin)["ResultSet"]["Rows"]
if len(rows) <= 1: print("  (no rows)")
for r in rows: print("  " + " | ".join(c.get("VarCharValue", "") for c in r["Data"]))'
}

if [ "${1:-}" = "setup" ]; then
  say "Creating database"; run_sql "CREATE DATABASE IF NOT EXISTS ti_lab"
  say "Creating table"
  table_sql="$(sed -n '/CREATE EXTERNAL TABLE/,$p' "$HERE/queries/00_create_table.sql")"
  run_sql "${table_sql%;*}" && echo "  table ti_lab.cloudtrail ready"
else
  [ -f "${1:-}" ] || { echo "Usage: $0 setup | <query.sql>"; exit 1; }
  sql="$(grep -v '^[[:space:]]*--' "$1" | sed "s/AKIA_REPLACE_ME/$KEY_ID/")"
  say "Running $1"; run_sql "${sql%;*}"
fi
