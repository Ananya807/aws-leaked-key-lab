#!/usr/bin/env bash
# Step 3a: create a low-privilege "service" user and an access key for it, then
# store the key in a local CLI profile. That profile plays the attacker who found
# the key in a public repo. The key never leaves your machine.
source "$(dirname "$0")/common.sh"
say "IAM user $VICTIM_USER with a read-only reporting policy"
admin iam create-user --user-name "$VICTIM_USER" --tags Key=lab,Value="$PREFIX" >/dev/null
admin iam put-user-policy --user-name "$VICTIM_USER" --policy-name reporting-readonly --policy-document '{
  "Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":[
    "s3:ListAllMyBuckets","ec2:DescribeInstances","ec2:DescribeRegions","iam:ListUsers"],"Resource":"*"}]}'
say "Access key -> profile $ATTACKER_PROFILE"
read -r KEY_ID SECRET < <(admin iam create-access-key --user-name "$VICTIM_USER" \
  --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)
aws configure set aws_access_key_id "$KEY_ID" --profile "$ATTACKER_PROFILE"
aws configure set aws_secret_access_key "$SECRET" --profile "$ATTACKER_PROFILE"
aws configure set region "$REGION" --profile "$ATTACKER_PROFILE"
echo "$KEY_ID" > "$HERE/.leaked_key_id"
echo "Leaked key id: $KEY_ID   (saved to .leaked_key_id; it's what you'll hunt for)"
echo "Wait ~15 s for IAM to propagate before running 03_attack.sh"
