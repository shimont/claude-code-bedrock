# One role for every developer who uses Claude Code
data "aws_caller_identity" "me" {}
locals { account = "arn:aws:iam::${data.aws_caller_identity.me.account_id}" }

resource "aws_iam_role" "claude_code" {
  name = "ClaudeCodeDeveloper"

  # Only people who sign in through IAM Identity Center
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { AWS = "${local.account}:root" }
      Condition = { ArnLike = {
        "aws:PrincipalArn" = "${local.account}:role/aws-reserved/sso.amazonaws.com/*"
      } }
    }]
  })
}

resource "aws_iam_role_policy" "bedrock" {
  name   = "ClaudeCodeBedrock"
  role   = aws_iam_role.claude_code.id
  policy = file("2-permissions-policy.json")
}
