-- DETECTION: an IAM user's long-term key that, within 10 minutes, calls
-- GetCallerIdentity and enumerates several services, hits several regions,
-- or gets AccessDenied repeatedly. That's the shape of someone testing a found key.
-- Real service keys tend to call the same few APIs from the same place.
WITH w AS (
  SELECT useridentity.accesskeyid AS key_id,
         useridentity.username     AS user_name,
         sourceipaddress,
         date_trunc('minute', from_iso8601_timestamp(eventtime)) AS ts_min,
         eventname, eventsource, awsregion, errorcode
  FROM ti_lab.cloudtrail
  WHERE day >= date_format(current_date - interval '1' day, '%Y/%m/%d')
    AND useridentity.type = 'IAMUser'
    AND useridentity.accesskeyid LIKE 'AKIA%'
)
SELECT key_id, user_name, sourceipaddress,
       min(ts_min)                                         AS first_seen,
       count(*)                                            AS calls,
       count(DISTINCT eventsource)                         AS services,
       count(DISTINCT awsregion)                           AS regions,
       sum(CASE WHEN errorcode IN ('AccessDenied','Client.UnauthorizedOperation',
                                   'AccessDeniedException') THEN 1 ELSE 0 END) AS denied,
       max(CASE WHEN eventname = 'GetCallerIdentity' THEN 1 ELSE 0 END)        AS whoami,
       array_agg(DISTINCT eventname)                       AS api_calls
FROM w
GROUP BY key_id, user_name, sourceipaddress, date_trunc('hour', ts_min),
         floor(minute(ts_min) / 10)
HAVING (max(CASE WHEN eventname = 'GetCallerIdentity' THEN 1 ELSE 0 END) = 1
        AND count(DISTINCT eventsource) >= 3)
    OR count(DISTINCT awsregion) >= 3
    OR sum(CASE WHEN errorcode IN ('AccessDenied','Client.UnauthorizedOperation',
                                   'AccessDeniedException') THEN 1 ELSE 0 END) >= 3
ORDER BY first_seen DESC;
