#!/usr/bin/env bash
# Step 2: a single-region CloudTrail trail (the new AWS experience doesn't allow
# multi-region trails) writing to a private S3 bucket,
# plus a bucket for Athena query results. One management-event trail is free;
# S3 storage for a lab is pennies.
source "$(dirname "$0")/common.sh"

make_bucket() {
  if [ "$REGION" = "us-east-1" ]; then admin s3api create-bucket --bucket "$1" >/dev/null
  else admin s3api create-bucket --bucket "$1" --create-bucket-configuration LocationConstraint="$REGION" >/dev/null; fi
  admin s3api put-public-access-block --bucket "$1" --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
}

say "Buckets"
make_bucket "$TRAIL_BUCKET"; make_bucket "$ATHENA_BUCKET"

say "Bucket policy allowing CloudTrail to write"
admin s3api put-bucket-policy --bucket "$TRAIL_BUCKET" --policy "{
  \"Version\":\"2012-10-17\",\"Statement\":[
   {\"Sid\":\"AclCheck\",\"Effect\":\"Allow\",\"Principal\":{\"Service\":\"cloudtrail.amazonaws.com\"},
    \"Action\":\"s3:GetBucketAcl\",\"Resource\":\"arn:aws:s3:::$TRAIL_BUCKET\",
    \"Condition\":{\"StringEquals\":{\"aws:SourceArn\":\"arn:aws:cloudtrail:$REGION:$ACCOUNT_ID:trail/$TRAIL_NAME\"}}},
   {\"Sid\":\"Write\",\"Effect\":\"Allow\",\"Principal\":{\"Service\":\"cloudtrail.amazonaws.com\"},
    \"Action\":\"s3:PutObject\",\"Resource\":\"arn:aws:s3:::$TRAIL_BUCKET/AWSLogs/$ACCOUNT_ID/*\",
    \"Condition\":{\"StringEquals\":{\"s3:x-amz-acl\":\"bucket-owner-full-control\",
      \"aws:SourceArn\":\"arn:aws:cloudtrail:$REGION:$ACCOUNT_ID:trail/$TRAIL_NAME\"}}}]}"

say "Trail"
admin cloudtrail create-trail --name "$TRAIL_NAME" --s3-bucket-name "$TRAIL_BUCKET" \
  --enable-log-file-validation >/dev/null
admin cloudtrail start-logging --name "$TRAIL_NAME"
admin cloudtrail get-trail-status --name "$TRAIL_NAME" --query IsLogging

say "Athena table SQL"
sed -e "s/{{TRAIL_BUCKET}}/$TRAIL_BUCKET/g" -e "s/{{ACCOUNT_ID}}/$ACCOUNT_ID/g" \
  "$HERE/queries/00_create_table.sql.tmpl" > "$HERE/queries/00_create_table.sql"
echo "Wrote queries/00_create_table.sql. Athena query results bucket: s3://$ATHENA_BUCKET/"
