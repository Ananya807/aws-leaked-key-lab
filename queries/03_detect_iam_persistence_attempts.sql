-- NOTE: needs IAM events in the trail, i.e. a trail in us-east-1 or a multi-region trail
-- (classic/advanced accounts). On the new AWS experience, use scripts/04_event_history.sh
-- for the same check.
-- DETECTION: anyone other than your admin trying to create users, keys or attach
-- policies, whether or not it succeeded. Failed attempts are still intent.
SELECT eventtime, useridentity.arn, useridentity.accesskeyid, eventname, errorcode,
       sourceipaddress, useragent, requestparameters
FROM ti_lab.cloudtrail
WHERE day >= date_format(current_date - interval '1' day, '%Y/%m/%d')
  AND eventsource = 'iam.amazonaws.com'
  AND eventname IN ('CreateUser','CreateAccessKey','AttachUserPolicy','PutUserPolicy',
                    'CreateLoginProfile','UpdateAssumeRolePolicy','AddUserToGroup')
  AND useridentity.arn NOT LIKE '%:root'
ORDER BY eventtime DESC;
