# Cloud Identity Attack Lab: Leaked Access Key

This lab simulates the most common cloud breach pattern, an IAM access key that
ends up somewhere public. It plays out what an attacker does with the key, then
uses CloudTrail and Athena to reconstruct the activity and detect it.

Everything is scripted, including teardown. It's designed to stay in the free tier.
On paid accounts, an optional $1 budget alert goes in first in case anything is left running.

**Step-by-step instructions for macOS: [RUNBOOK.md](RUNBOOK.md).**

**Why this lab:** Scattered Spider ([written assessment](https://github.com/Annaya807/scattered-spider-assessment)) breaks in through identities, not
malware. Once it has an account, it looks around the cloud environment and tries to add credentials
for itself. This lab runs that pattern in AWS on a small scale and builds the detections for it.

## Run it

Step by step: **[RUNBOOK.md](RUNBOOK.md)**. It's written for AWS's new sign-up experience (projects,
free plan, a single region), and the scripts work on classic accounts too.

| Step | Script | What happens |
|---|---|---|
| 1 | `scripts/01_cloudtrail.sh` | Creates a single-region trail with a private S3 bucket and log-file validation, and generates the Athena table SQL |
| 2a | `scripts/02_leak_key.sh` | Creates the low-privilege user `svc-reporting` and its access key, stored in the local `lab-attacker` profile |
| 2b | `scripts/03_attack.sh` | The "attacker" runs whoami, enumerates users, buckets and regions, then tries to escalate and persist |
| 3 | `scripts/04_event_history.sh` | Pulls the key's full activity from CloudTrail Event History, in the project's region and in `us-east-1` (IAM) |
| 4 | `queries/*.sql` in Athena | Reconstructs the activity from the trail and runs the detections |
| 4b | `scripts/05_athena.sh` | Creates the Athena table and runs any query file from the terminal (no console needed) |
| 5 | `scripts/99_teardown.sh` | Deletes the user, keys, trail, Athena database and buckets |

`scripts/00_budget_alert.sh` is optional. It's for paid accounts; the new experience's free plan can't incur charges.

**A gotcha worth knowing:** IAM is a global service, so it records its CloudTrail events in `us-east-1`. A
single-region trail anywhere else never sees `CreateUser` or `CreateAccessKey`, which are exactly the
persistence attempts you most want to catch. In production, use a multi-region trail. On accounts
that can't (like this one), query Event History in `us-east-1` too, which is what step 3 does.

## Detections

| Query | Catches | Why it works |
|---|---|---|
| `01_what_did_the_key_do` | Full timeline for one key | Incident scoping: everything the key touched |
| `02_detect_recon_burst` | GetCallerIdentity plus 3 or more services, 3 or more regions, or 3 or more denials in 10 minutes from one long-term key | Real service keys are repetitive. Someone testing a found key is not |
| `03_detect_iam_persistence_attempts` | CreateUser / CreateAccessKey / AttachUserPolicy by anyone except your admin | Failed attempts still show intent (needs IAM events in the trail; otherwise step 3 covers it) |
| `04_new_source_for_key` | A key used from an IP it has never used before | Needs weeks of history to be useful (included to show the method) |

Map these to ATT&CK: T1078.004 (Valid Accounts: Cloud Accounts), T1087.004
(Account Discovery: Cloud Account), T1580 (Cloud Infrastructure Discovery),
and T1098.001 (Account Manipulation: Additional Cloud Credentials).

## Results

Run on 2026-12-19 (UTC) in a free-plan project in `us-east-2`. Source IPs are left out.

**Attack timeline** (`scripts/04_event_history.sh`, from CloudTrail Event History). The leaked key made
14 calls in 8 seconds. 11 are shown here; the other 3 (EC2 calls to other regions) are recorded in those regions.

| Time (UTC) | Recorded in | API call | Result |
|---|---|---|---|
| 04:47:55 | us-east-2 | sts:GetCallerIdentity | allowed |
| 04:47:56 | us-east-1 | iam:ListUsers | allowed |
| 04:47:56 | us-east-2 | s3:ListBuckets | allowed |
| 04:47:57 | us-east-2 | ec2:DescribeRegions | allowed |
| 04:47:57 | us-east-1 | ec2:DescribeInstances | Client.UnauthorizedOperation |
| 04:48:00 | us-east-1 | iam:ListAttachedUserPolicies | AccessDenied |
| 04:48:00 | us-east-1 | iam:CreateUser | AccessDenied |
| 04:48:01 | us-east-1 | iam:AttachUserPolicy | AccessDenied |
| 04:48:01 | us-east-1 | iam:CreateAccessKey | AccessDenied |
| 04:48:02 | us-east-2 | secretsmanager:ListSecrets | AccessDenied (sent over IPv6) |
| 04:48:03 | us-east-2 | ec2:RunInstances | Client.InvalidAMIID.Malformed |

Every recon call the key's policy allowed went through, and every escalation and persistence attempt was blocked.

**Detection** (`queries/02_detect_recon_burst.sql`, Athena over the trail's logs): **fired on the leaked key.**

| Key | User | Calls | Services | Called GetCallerIdentity | API calls |
|---|---|---|---|---|---|
| AKIA...3QEX (since deleted) | svc-reporting | 4 | 3 | yes | GetCallerIdentity, RunInstances, ListBuckets, DescribeRegions |

All lab resources were deleted afterwards and confirmed gone (no trails, no buckets, user not found).

## Lessons learned

1. **A single-region trail misses the identity attack.** IAM records its events in `us-east-1`. The trail in
   `us-east-2` captured none of the 5 IAM calls, including all 4 escalation and persistence attempts. Only
   Event History in `us-east-1` had them. In production: a multi-region trail, or at least also check `us-east-1`.
2. **Don't group detections by source IP.** The same laptop reached Secrets Manager over IPv6 and everything
   else over IPv4, so one attacker looked like two. The denied `ListSecrets` call landed in a separate group,
   which is why the flagged row shows no denials. Grouping by access key alone would have caught 4 services
   and a denial in one row.
3. **Check that your test measures what you think.** `RunInstances --dry-run` with a made-up image ID failed
   validation (`InvalidAMIID.Malformed`) before AWS checked permissions, so it says nothing about access. A
   real image ID would have produced a genuine authorization result.
4. **Least privilege limited the damage, but not the recon.** The key couldn't escalate, yet it could still list
   IAM users and S3 buckets: enough for an attacker to plan the next step.
5. **Timing:** every event was available in Event History when checked 23 minutes after the attack.
