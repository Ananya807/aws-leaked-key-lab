#!/usr/bin/env bash
# Step 5: delete everything the lab created. Safe to run more than once.
source "$(dirname "$0")/common.sh"
set +e
say "IAM user and keys"
for k in $(admin iam list-access-keys --user-name "$VICTIM_USER" --query 'AccessKeyMetadata[].AccessKeyId' --output text 2>/dev/null); do
  admin iam delete-access-key --user-name "$VICTIM_USER" --access-key-id "$k"; done
admin iam delete-user-policy --user-name "$VICTIM_USER" --policy-name reporting-readonly 2>/dev/null
admin iam delete-user --user-name "$VICTIM_USER" 2>/dev/null && echo "user deleted"
aws configure set aws_access_key_id "" --profile "$ATTACKER_PROFILE"
aws configure set aws_secret_access_key "" --profile "$ATTACKER_PROFILE"
rm -f "$HERE/.leaked_key_id"
say "Trail"
admin cloudtrail delete-trail --name "$TRAIL_NAME" 2>/dev/null && echo "trail deleted"
say "Athena database"
admin athena start-query-execution --query-string "DROP DATABASE IF EXISTS ti_lab CASCADE" \
  --result-configuration "OutputLocation=s3://$ATHENA_BUCKET/" >/dev/null 2>&1
sleep 5
say "Buckets (this permanently deletes the lab's logs)"
for b in "$TRAIL_BUCKET" "$ATHENA_BUCKET"; do admin s3 rb "s3://$b" --force 2>/dev/null && echo "deleted $b"; done
echo "Teardown done."
