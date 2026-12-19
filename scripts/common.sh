#!/usr/bin/env bash
# shellcheck disable=SC2034  # variables are used by the scripts that source this file
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/lab.env"
export AWS_REGION="$REGION" AWS_DEFAULT_REGION="$REGION"
admin() { aws --profile "$ADMIN_PROFILE" "$@"; }
ACCOUNT_ID="$(admin sts get-caller-identity --query Account --output text)"
TRAIL_BUCKET="${PREFIX}-cloudtrail-${ACCOUNT_ID}"
ATHENA_BUCKET="${PREFIX}-athena-results-${ACCOUNT_ID}"
TRAIL_NAME="${PREFIX}-trail"
say() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
