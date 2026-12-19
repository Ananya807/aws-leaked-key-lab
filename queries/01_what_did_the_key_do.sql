-- Timeline of everything the leaked key did in your project's region (replace the key id).
-- IAM calls (ListUsers, CreateUser, ...) are recorded in us-east-1 and won't be in a
-- single-region trail elsewhere: scripts/04_event_history.sh shows those.
SELECT eventtime, awsregion, eventsource, eventname, errorcode, sourceipaddress, useragent
FROM ti_lab.cloudtrail
WHERE day >= date_format(current_date - interval '2' day, '%Y/%m/%d')
  AND useridentity.accesskeyid = 'AKIA_REPLACE_ME'
ORDER BY eventtime;
