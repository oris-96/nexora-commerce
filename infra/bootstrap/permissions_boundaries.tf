data "aws_caller_identity" "deployment_security" {}

locals {
  deployment_account_id = data.aws_caller_identity.deployment_security.account_id

  dev_flow_logs_role_name = "nexora-commerce-dev-vpc-flow-logs"

  dev_flow_logs_group_name = "/aws/vpc/nexora-commerce/dev/flow-logs"

  dev_flow_logs_group_arn = "arn:aws:logs:us-east-1:${local.deployment_account_id}:log-group:${local.dev_flow_logs_group_name}"

  dev_flow_logs_role_arn = "arn:aws:iam::${local.deployment_account_id}:role/${local.dev_flow_logs_role_name}"

  dev_reconciliation_policy_arn = "arn:aws:iam::${local.deployment_account_id}:policy/nexora-commerce-dev-reconciliation-workload"
}

data "aws_iam_policy_document" "dev_flow_logs_boundary" {
  statement {
    sid    = "AllowApprovedLogDelivery"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]

    resources = [
      local.dev_flow_logs_group_arn,
      "${local.dev_flow_logs_group_arn}:*"
    ]
  }

  statement {
    sid    = "AllowLogGroupDiscovery"
    effect = "Allow"

    actions = [
      "logs:DescribeLogGroups"
    ]

    resources = ["*"]
  }
}

resource "aws_iam_policy" "dev_flow_logs_boundary" {
  name        = "nexora-commerce-dev-flow-logs-boundary"
  description = "Maximum identity permissions for development VPC Flow Logs delivery"

  policy = data.aws_iam_policy_document.dev_flow_logs_boundary.json

  tags = {
    Project     = "nexora-commerce"
    Environment = "dev"
    Component   = "IAMGovernance"
    Purpose     = "PermissionsBoundary"
    ManagedBy   = "Terraform"
  }
}