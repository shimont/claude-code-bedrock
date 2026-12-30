# Claude Code on Amazon Bedrock with Opus 5.6, for a whole team

To run Claude Code on Amazon Bedrock with Opus 5.6, an admin turns on the `aws_review` data retention mode in each Region you use, creates one IAM role that can call the models, and puts one `managed-settings.json` file on every laptop. Developers sign in with the company login, and they don't need a Claude subscription.

- Video, the whole setup step by step (8 minutes): https://youtu.be/Kupw-kHUE8E
- Article, with the screenshots and the errors I got: https://www.linkedin.com/pulse/claude-code-billed-through-your-aws-account-full-amazon-shimon-tolts-hknsf/

Tested on December 26 and 28, 2026, in us-east-1, with Claude Code 2.1.358.

| File | What it is |
|---|---|
| `main.tf`, `versions.tf` | The IAM role in Terraform |
| `1-trust-policy.json` | Who can use the role, if you create it in the console. Replace `YOUR-ACCOUNT-ID` |
| `2-permissions-policy.json` | What the role can do |
| `aws-config.example` | The two AWS profiles for `~/.aws/config` |
| `managed-settings.json` | The team file for Claude Code |
| `preflight.sh` | A read-only check of the laptop and the account. It needs the AWS CLI and `jq` |

## The steps

1. Ask your security team about the 30 days: AWS keeps the prompts and answers for this model for up to 30 days, and a person at AWS can read flagged ones.
2. Turn on data retention, in every Region you use (`admin` is the AWS profile of your own admin sign-in):

   ```bash
   aws bedrock put-account-data-retention --mode aws_review --region us-east-1 --profile admin
   ```

3. Create the role: `terraform init`, then `terraform apply`.
4. Put `managed-settings.json` on every laptop. Linux and WSL: `/etc/claude-code/`. macOS: `/Library/Application Support/ClaudeCode/`. Windows: `C:\Program Files\ClaudeCode\`.
5. Fill in `aws-config.example` and add it to `~/.aws/config`. Don't replace a file that you already have.
6. Run `aws sso login --profile signin`, then `./preflight.sh us-east-1`, then `claude`.

The model IDs start with `us.`, for the US and Canada Regions. In the other commercial Regions, check which ID your account lists.

## API Error: 400 data retention mode 'default' is not available for this model

Data retention is not turned on for Opus 5.6 in this Region. Do step 2 for the Region that you use.

## "not enabled in this account" in the Claude Code setup menu

For Opus 5.6, check data retention first. The menu doesn't say that this is the reason.

## Undo it

Run `terraform destroy`, or delete the role in the console. Then set the retention mode back:

```bash
aws bedrock put-account-data-retention --mode inherit --region us-east-1 --profile admin
```

By Shimon Tolts, AWS Community Hero and Claude Ambassador. I test new AWS and Claude releases on a real account: [subscribe on YouTube](https://www.youtube.com/@ShimOnOps?sub_confirmation=1).
