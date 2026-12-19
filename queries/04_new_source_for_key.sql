-- HUNT: keys seen from a source IP or user agent they never used before today.
-- With a 1-day lab this mostly shows the method; with weeks of logs it's a real signal.
WITH hist AS (
  SELECT DISTINCT useridentity.accesskeyid AS key_id, sourceipaddress, useragent
  FROM ti_lab.cloudtrail
  WHERE day BETWEEN date_format(current_date - interval '30' day, '%Y/%m/%d')
                AND date_format(current_date - interval '1' day, '%Y/%m/%d')
),
today AS (
  SELECT useridentity.accesskeyid AS key_id, useridentity.username AS user_name,
         sourceipaddress, useragent, count(*) AS calls, min(eventtime) AS first_seen
  FROM ti_lab.cloudtrail
  WHERE day = date_format(current_date, '%Y/%m/%d') AND useridentity.accesskeyid LIKE 'AKIA%'
  GROUP BY 1, 2, 3, 4
)
SELECT t.* FROM today t
LEFT JOIN hist h ON h.key_id = t.key_id AND h.sourceipaddress = t.sourceipaddress
WHERE h.key_id IS NULL
ORDER BY first_seen;
