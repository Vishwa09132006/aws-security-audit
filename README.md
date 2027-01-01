# AWS Cloud Security Audit

## *Currently being updated right now since I want to integrate Docker so whoever wants to run this security audit can do so smoothly. Thank you.* 

An automated cloud security monitoring tool that scans your AWS account for common misconfigurations, generates a detailed report, and sends real-time email alerts when issues are found — running entirely on autopilot via GitHub Actions.

**Live demo:** check the [Actions tab](https://github.com/Vishwa09132006/aws-security-audit/actions) to see the latest audit run and download the report.

* * *

## What it does
![](images/aws-security-audit-DIAGRAM.png)
Every week at 9am UTC this tool automatically audits your AWS environment across 6 security checks, uploads a timestamped report to S3, and emails you instantly if anything needs attention.

```
Scheduled trigger (weekly at 9am) or push to main
              ↓
      GitHub Actions runner
              ↓
    6 security checks fire against your AWS account
              ↓
    Color coded report generated with remediation steps
              ↓
    Report uploaded to S3 (permanent record)
              ↓
    Email alert sent via SNS if any failures found
              ↓
    Report saved as GitHub artifact (30 days)
```

* * *

## Security checks
The **actual** security check commands **GitHub Actions** runs once a week are available [here](audit-scripts.txt)
| # | Check | What it looks for |
| --- | --- | --- |
| 1 | Root account access keys | Active keys on the root account — highest severity risk |
| 2 | S3 bucket public access | Buckets with public access enabled unexpectedly |
| 3 | Security groups | Inbound rules open to `0.0.0.0/0` (entire internet) |
| 4 | IAM MFA | Users without Multi-Factor Authentication enabled |
| 5 | CloudTrail logging | Whether API activity is being logged across the account |
| 6 | Password policy | Whether a custom IAM password policy is enforced |

* * *

## Sample output

```
=======================================================
         AWS Cloud Security Audit
         Sat Sep 12 14:22:26 EDT 2026
=======================================================

[CHECK 1] Root Account Access Keys
  ✅ [PASS] Root account has no active access keys

[CHECK 2] S3 Bucket Public Access
  ✅ [PASS] vp-cloud-backups-2026 — Fully private
  ⚠️  [WARN] vp-cloud-portfolio-2026 — Public access enabled (static website)

[CHECK 3] Security Groups Open to Internet
  ✅ [PASS] No security groups with unrestricted inbound access found

[CHECK 4] IAM Users Without MFA
  ❌ [FAIL] vp-cli-user — MFA not enabled
     → Fix: AWS Console → IAM → Users → Security Credentials → Assign MFA device

[CHECK 5] CloudTrail Logging
  ❌ [FAIL] No CloudTrail trails found — API activity is not being logged
     → Fix: aws cloudtrail create-trail --name my-trail --s3-bucket-name YOUR_BUCKET

[CHECK 6] IAM Password Policy
  ❌ [FAIL] No custom password policy configured
     → Fix: aws iam update-account-password-policy --minimum-password-length 12 ...

=======================================================
 Score: 3/7 checks passed
 4 issue(s) need attention — see log for remediation steps
=======================================================
```

* * *

## Features

**Runs anywhere with Docker** — the AWS CLI and Python are bundled in the image. Nothing to install on your machine, and it behaves the same on Linux, macOS, and Windows (WSL).
 
**Real-time alerts** — AWS SNS sends an email the moment a failure is detected, including the score and a direct link to the full report in S3.
 
**Detailed remediation** — every FAIL includes the exact fix, whether that's a console path or a CLI command to run. No Googling required.
 
**Permanent audit history** — every report is uploaded to S3 with a timestamp so you can track your security posture over time and see whether issues are being resolved.
 
**Works on any AWS account** — the script discovers your buckets, users, and security groups dynamically. Your account-specific settings live in a `.env` file, never in the code.
 
**Secrets stay out of the image** — credentials are passed in when the container starts. They are never baked into the image or committed to git.
 
**Auto cleanup** — local log files older than 7 days are deleted automatically to prevent disk bloat.

* * *

## AWS services used

-   **IAM** — reads users, MFA devices, password policy, root account summary
-   **S3** — checks public access settings, stores audit reports
-   **EC2** — scans security group inbound rules
-   **CloudTrail** — checks if API logging is enabled
-   **SNS** — sends email alerts on failure
-   **GitHub Actions** — schedules and runs the audit automatically
-   **Docker** — packages the audit so it runs the same everywhere

* * *

## Running it yourself

**Prerequisites:**

You need an AWS account, [Docker](https://docs.docker.com/get-docker/), and about 15 minutes. Steps 1–3 set up the AWS side once. Steps 4–6 run the audit.
 
> **Windows users:** use WSL2 with Docker Desktop and run the commands below inside your WSL terminal.
 
### Step 1: Create an S3 bucket for your reports
 
Reports are uploaded to the first bucket in your account whose name contains the word `backups`, under a `security-audits/` folder.
 
1. AWS Console → **S3** → **Create bucket**
2. Name it something like `yourname-audit-backups-2026` (bucket names are globally unique)
3. Leave **Block all public access** turned **on**
 
Or from the CLI:
 
```bash
aws s3 mb s3://yourname-audit-backups-2026
```
 
### Step 2: Create an SNS topic for email alerts
 
1. AWS Console → **SNS** → **Topics** → **Create topic**
2. Type: **Standard**, name: `security-audit-alerts`
3. Open the topic → **Create subscription** → Protocol: **Email** → enter your email
4. **Check your inbox and click "Confirm subscription".** No alerts are sent until you do.
5. Copy the topic **ARN** (it looks like `arn:aws:sns:us-east-1:123456789012:security-audit-alerts`). You need it in Step 5.
 
### Step 3: Create an IAM user and access key
 
Never use your root account for this. Create a dedicated user with only the permissions the audit needs.
 
1. AWS Console → **IAM** → **Users** → **Create user** (for example `audit-user`). Leave console access off.
2. **Attach policies directly** and add the AWS-managed policy **`SecurityAudit`**. This lets the audit read your IAM, S3, EC2, and CloudTrail settings.
3. Add a small inline policy so it can publish alerts and upload reports. Replace the two placeholders with your topic ARN and bucket name:
 
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "sns:Publish",
      "Resource": "YOUR_SNS_TOPIC_ARN"
    },
    {
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::YOUR_BUCKET_NAME/security-audits/*"
    }
  ]
}
```
 
4. Open the user → **Security credentials** → **Create access key** → choose **Command Line Interface (CLI)** → create it.
5. Copy the **Access key ID** and **Secret access key** now. AWS shows the secret only once.
 
### Step 4: Clone the repo and build the image
 
```bash
git clone https://github.com/Vishwa09132006/aws-security-audit.git
cd aws-security-audit
docker build -t aws-security-audit .
```
 
### Step 5: Add your settings to `.env`
 
Copy the template and fill in your own values:
 
```bash
cp .env.example .env
nano .env
chmod 600 .env
```
 
Your `.env` should look like this, with no quotes and no spaces around `=`:
 
```
AWS_ACCESS_KEY_ID=AKIA................
AWS_SECRET_ACCESS_KEY=....................................
AWS_DEFAULT_REGION=us-east-1
SNS_TOPIC_ARN=arn:aws:sns:us-east-1:123456789012:security-audit-alerts
```
 
`.env` is listed in both `.gitignore` and `.dockerignore`, so your keys are never committed to git or copied into the image. **Never commit this file.**
 
### Step 6: Run the audit
 
```bash
docker run --rm --env-file .env aws-security-audit
```
 
You'll see the color-coded report in your terminal. The report is also uploaded to `s3://YOUR_BUCKET/security-audits/`, and if any check fails you'll get an email. `--rm` deletes the container when it finishes.
 
**Optional:** to also keep a copy of the report on your machine, mount the logs folder:
 
```bash
docker run --rm --env-file .env -v "$(pwd)/logs:/audit/logs" aws-security-audit
```
 
### Troubleshooting
 
| Problem | Fix |
| --- | --- |
| `AccessDenied` on a check | The IAM user is missing `SecurityAudit`. Re-check Step 3. |
| `AccessDenied` on upload or alert | Check the inline policy's bucket name and topic ARN for typos. |
| No email arrives | Confirm the SNS subscription from the email AWS sent. Check spam. |
| Report header shows a blank region | Make sure `AWS_DEFAULT_REGION` is set in `.env`. |
| `InvalidClientTokenId` | The access key was typed wrong or was deactivated. Make a new one. |
| `permission denied` running docker | Start Docker Desktop, or add your user to the `docker` group. |
 
### Optional: schedule it with GitHub Actions
 
To run the audit automatically every day, fork this repo and add your credentials as secrets under **Settings → Secrets and variables → Actions**:
 
-   `AWS_ACCESS_KEY_ID`
-   `AWS_SECRET_ACCESS_KEY`
 
Push to `main` and the workflow in `.github/workflows/security-audit.yml` runs on a schedule, on every push, and on demand from the Actions tab. Reports are saved as downloadable artifacts for 30 days.
 
### Cleaning up
 
When you're done testing, delete the IAM access key (IAM → Users → Security credentials → Deactivate, then Delete) and remove `.env`. Rotate your keys every 90 days.
 
* * *
 
## Feedback & Issues
 
If you run into any errors or have suggestions while using this project, feel free to open an issue in this repo — I'd love to know how it works across different AWS environments.
 
Connect with me on LinkedIn: [Vishwa P.](https://www.linkedin.com/in/vishwa-patel-31a237355)
 
Read my Medium Articles at: [Vishwapat](https://medium.com/@vishwapat00)
 