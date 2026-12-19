#!/usr/bin/env bash
# OPTIONAL. A $1 monthly budget that e-mails you at 50% and 100% of actual spend.
# Skip it on the new AWS experience's free plan, which can't incur charges until you
# upgrade. Run it first on a paid or 'advanced' account.
source "$(dirname "$0")/common.sh"
say "Creating \$1 budget alert -> $ALERT_EMAIL"
admin budgets create-budget --account-id "$ACCOUNT_ID" \
  --budget "{\"BudgetName\":\"${PREFIX}-1usd\",\"BudgetLimit\":{\"Amount\":\"1\",\"Unit\":\"USD\"},\"TimeUnit\":\"MONTHLY\",\"BudgetType\":\"COST\"}" \
  --notifications-with-subscribers "[
    {\"Notification\":{\"NotificationType\":\"ACTUAL\",\"ComparisonOperator\":\"GREATER_THAN\",\"Threshold\":50,\"ThresholdType\":\"PERCENTAGE\"},
     \"Subscribers\":[{\"SubscriptionType\":\"EMAIL\",\"Address\":\"$ALERT_EMAIL\"}]},
    {\"Notification\":{\"NotificationType\":\"ACTUAL\",\"ComparisonOperator\":\"GREATER_THAN\",\"Threshold\":100,\"ThresholdType\":\"PERCENTAGE\"},
     \"Subscribers\":[{\"SubscriptionType\":\"EMAIL\",\"Address\":\"$ALERT_EMAIL\"}]},
    {\"Notification\":{\"NotificationType\":\"FORECASTED\",\"ComparisonOperator\":\"GREATER_THAN\",\"Threshold\":100,\"ThresholdType\":\"PERCENTAGE\"},
     \"Subscribers\":[{\"SubscriptionType\":\"EMAIL\",\"Address\":\"$ALERT_EMAIL\"}]}]"
echo "Done. Check the console under Billing > Budgets."
