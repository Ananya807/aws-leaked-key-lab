# Runbook: Cloud Identity Attack Lab (macOS, new AWS experience)

This is for accounts made with AWS's new sign-up, the one with **projects**, a free plan, and a Google/GitHub/Apple
login. It takes about 45–60 minutes, much of it waiting. **The free plan can't charge you** until you
upgrade to a paid plan, so there's no budget step.
**Never paste an access key or secret into a chat, a file in this repo, or a screenshot.**

## Part A: Check your project's region (browser)

Open **settings.aws.com**, then **Project**, then **Additional info**, and note the **Region**. US addresses get
`us-east-2`, which is what `lab.env` already uses. If yours is different, change `REGION=` in `lab.env`.

## Part B: Terminal setup

Install the AWS CLI (it needs version 2.32 or newer for `aws login`):

```bash
curl "https://awscli.amazonaws.com/AWSCLIV2.pkg" -o AWSCLIV2.pkg
sudo installer -pkg AWSCLIV2.pkg -target /
aws --version
```

Sign the CLI in with the same login you use for the console. A browser window opens; pick your project:

```bash
aws login
aws sts get-caller-identity
```

There are no admin access keys to create or copy. `aws login` gives the CLI short-lived credentials that
renew automatically.

## Part C: Run the lab

From the `05-cloud-identity-lab` folder:

```bash
bash scripts/01_cloudtrail.sh
bash scripts/02_leak_key.sh
```
`02_leak_key.sh` prints the leaked key's ID (it starts with `AKIA`) and saves it to `.leaked_key_id`.
The ID alone isn't secret. Wait 15 seconds, then:

```bash
bash scripts/03_attack.sh
```
Some calls say `allowed` and some say `denied`. The denials are the point: they're the attacker
trying to escalate. Calls to regions outside your project's region are also denied, by the project's own rules.

**Wait about 15 minutes** for CloudTrail to record everything.

## Part D: Investigate

**1. Event History (fastest, terminal):**

```bash
bash scripts/04_event_history.sh
```
This shows every call the leaked key made, with `allowed` or the error code, in two places:
- your project's region: STS, S3, EC2 and Secrets Manager calls
- `us-east-1`: IAM calls like `ListUsers` and `CreateUser`. IAM is a global service and records its
  events there, which is why your single-region trail doesn't catch them.

Copy that output (or screenshot it) for the README.

**2. Athena (browser), searching the trail's logs with SQL:**
1. Open **Athena** in the console. If it asks for a query result location, choose **Edit settings** and set it to
   `s3://ti-lab-athena-results-<your account id>/` (`01_cloudtrail.sh` printed it).
2. Run `queries/00_create_table.sql` (created by `01_cloudtrail.sh`): the `CREATE DATABASE` line first, then `CREATE TABLE`.
3. Open `queries/01_what_did_the_key_do.sql`, put your key ID in place of `AKIA_REPLACE_ME`, and run it.
4. Run `queries/02_detect_recon_burst.sql`. It should flag the leaked key.
5. `03_detect_iam_persistence_attempts.sql` needs IAM events in the trail, so on this account type it comes back
   empty. That's expected, and Event History (step 1) covers it. Note this in the README; it's a real-world gotcha.
6. Screenshot the results.

## Part E: Tear down

```bash
bash scripts/99_teardown.sh
```
This deletes the test user and its key, the trail, the Athena database and both buckets.

## If something fails

| Symptom | Fix |
|---|---|
| `aws: error: argument command: Invalid choice: 'login'` | The CLI is too old. Reinstall it with Part B's commands. |
| `aws login` opens the wrong project | Run `aws login` again and pick the right project on the sign-in page |
| `02_leak_key.sh`: AccessDenied on `CreateUser` or `CreateAccessKey` | Your project's rules may block creating IAM users. Paste the error to Claude. |
| `01_cloudtrail.sh`: BucketAlreadyExists | Change `PREFIX` in `lab.env` to something unique and run it again |
| `01_cloudtrail.sh`: InsufficientS3BucketPolicy | Wait 30 seconds, then run `01_cloudtrail.sh` again |
| `04_event_history.sh` shows "none yet" | Events take 5–15 minutes. Wait and run it again. |
| Athena returns no rows | Logs haven't reached S3 yet. Check the bucket for `AWSLogs/.../CloudTrail/us-east-2/<today>/` |

Paste any error into the chat and Claude will help you fix it.
