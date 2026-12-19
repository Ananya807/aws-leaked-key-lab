#!/usr/bin/env bash
# Step 4a: everything the leaked key did, straight from CloudTrail Event History
# (last 90 days, no trail or Athena needed). Checks two regions:
#   REGION         your project's region: STS, S3, EC2, Secrets Manager calls
#   GLOBAL_REGION  us-east-1, where IAM records its events (ListUsers, CreateUser, ...)
# A single-region trail outside us-east-1 doesn't capture those IAM events, so
# this is how you see them. Saves raw JSON to results/ for the write-up.
source "$(dirname "$0")/common.sh"
KEY_ID="${1:-$(cat "$HERE/.leaked_key_id" 2>/dev/null || true)}"
[ -n "$KEY_ID" ] || { echo "Usage: $0 <leaked key id>  (or run 02_leak_key.sh first)"; exit 1; }
mkdir -p "$HERE/results"
for r in "$REGION" "$GLOBAL_REGION"; do
  say "Events for $KEY_ID recorded in $r"
  out="$HERE/results/event_history_${r}.json"
  admin cloudtrail lookup-events --region "$r" --max-results 50 \
    --lookup-attributes AttributeKey=AccessKeyId,AttributeValue="$KEY_ID" --output json > "$out" \
    || { echo "  (lookup failed in $r)"; continue; }
  python3 - "$out" <<'PY'
import json, sys
events = json.load(open(sys.argv[1])).get("Events", [])
if not events:
    print("  none yet (events can take ~5-15 minutes to appear)")
for e in sorted(events, key=lambda e: e["EventTime"]):
    d = json.loads(e["CloudTrailEvent"])
    print(f"  {d['eventTime']}  {d['eventSource'].split('.')[0]:15} {d['eventName']:28} "
          f"{d.get('errorCode', 'allowed'):28} {d.get('sourceIPAddress', '')}")
PY
done
echo; echo "Saved raw events to results/. Screenshot or paste this output for the README."
