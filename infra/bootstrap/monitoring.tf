locals {
  monitor        = "nexora-commerce-dev-inspector"
  monitor_arn    = "us-east-1:${local.deployment_account_id}"
  monitor_topic  = "arn:aws:sns:${local.monitor_arn}:${local.monitor}"
  monitor_queue  = "arn:aws:sqs:${local.monitor_arn}:${local.monitor}-failed"
  monitor_routes = ["urgent", "routine", "closed", "scan", "coverage"]
  monitor_rules  = [for r in local.monitor_routes : "arn:aws:events:${local.monitor_arn}:rule/${local.monitor}-${r}"]
  monitor_alarms = [for r in concat(local.monitor_routes, ["dlq"]) : "arn:aws:cloudwatch:${local.monitor_arn}:alarm:${local.monitor}-${r}"]
  monitor_region = { StringEquals = { "aws:RequestedRegion" = "us-east-1" } }
  monitor_read = [
    { Effect = "Allow", Action = ["inspector2:BatchGetAccountStatus", "inspector2:GetConfiguration", "ecr:GetRegistryScanningConfiguration", "cloudwatch:DescribeAlarms"], Resource = "*", Condition = local.monitor_region },
    { Effect = "Allow", Action = ["events:DescribeRule", "events:ListTargetsByRule", "events:ListTagsForResource"], Resource = local.monitor_rules },
    { Effect = "Allow", Action = ["sqs:GetQueueAttributes", "sqs:GetQueueUrl", "sqs:ListQueueTags"], Resource = local.monitor_queue },
    { Effect = "Allow", Action = ["cloudwatch:ListTagsForResource"], Resource = local.monitor_alarms }
  ]
}

resource "aws_iam_service_linked_role" "inspector" {
  aws_service_name = "inspector2.amazonaws.com"
  lifecycle { prevent_destroy = true }
}

resource "aws_kms_key" "monitor" {
  description             = "Inspector operations SNS encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 30
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Principal = { AWS = "arn:aws:iam::${local.deployment_account_id}:root" }, Action = "kms:*", Resource = "*" },
      { Effect = "Allow", Principal = { Service = "cloudwatch.amazonaws.com" }, Action = ["kms:GenerateDataKey", "kms:Decrypt"], Resource = "*", Condition = { ArnEquals = { "aws:SourceArn" = local.monitor_alarms } } }
    ]
  })
  lifecycle { prevent_destroy = true }
}

resource "aws_kms_alias" "monitor" {
  name          = "alias/${local.monitor}"
  target_key_id = aws_kms_key.monitor.key_id
}

resource "aws_iam_policy" "notify" {
  name = "${local.monitor}-notify"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = "sns:Publish", Resource = local.monitor_topic },
      { Effect = "Allow", Action = ["kms:GenerateDataKey", "kms:Decrypt"], Resource = aws_kms_key.monitor.arn, Condition = { StringEquals = { "kms:ViaService" = "sns.us-east-1.amazonaws.com" } } }
    ]
  })
}

resource "aws_iam_role" "notify" {
  name                 = local.monitor
  permissions_boundary = aws_iam_policy.notify.arn
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow", Principal = { Service = "events.amazonaws.com" }, Action = "sts:AssumeRole",
      Condition = { ArnEquals = { "aws:SourceArn" = local.monitor_rules }, StringEquals = { "aws:SourceAccount" = local.deployment_account_id } }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "notify" {
  role       = aws_iam_role.notify.name
  policy_arn = aws_iam_policy.notify.arn
}

resource "aws_iam_policy" "monitor_read" {
  name   = "${local.monitor}-read"
  policy = jsonencode({ Version = "2012-10-17", Statement = local.monitor_read })
}

resource "aws_iam_role_policy_attachment" "monitor_read" {
  role       = aws_iam_role.dev_planning.name
  policy_arn = aws_iam_policy.monitor_read.arn
}

resource "aws_iam_policy" "monitor_deploy" {
  name = "${local.monitor}-provision"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(local.monitor_read, [
      { Effect = "Allow", Action = ["inspector2:Enable", "inspector2:UpdateConfiguration", "ecr:PutRegistryScanningConfiguration"], Resource = "*", Condition = local.monitor_region },
      {
        Effect    = "Allow"
        Action    = "iam:CreateServiceLinkedRole"
        Resource  = aws_iam_service_linked_role.inspector.arn
        Condition = { StringEquals = { "iam:AWSServiceName" = "inspector2.amazonaws.com" } }
      },
      { Effect = "Allow", Action = "iam:PassRole", Resource = "arn:aws:iam::${local.deployment_account_id}:role/${local.monitor}", Condition = { StringEquals = { "iam:PassedToService" = "events.amazonaws.com" } } },
      { Effect = "Allow", Action = ["events:PutRule", "events:TagResource", "events:EnableRule"], Resource = local.monitor_rules },
      { Effect = "Allow", Action = "events:PutTargets", Resource = local.monitor_rules, Condition = { "ForAllValues:ArnEquals" = { "events:TargetArn" = [local.monitor_topic] }, Null = { "events:TargetArn" = "false" } } },
      { Effect = "Allow", Action = ["sqs:CreateQueue", "sqs:SetQueueAttributes", "sqs:TagQueue"], Resource = local.monitor_queue },
      { Effect = "Allow", Action = ["cloudwatch:PutMetricAlarm", "cloudwatch:TagResource"], Resource = local.monitor_alarms }
    ])
  })
}

resource "aws_iam_role_policy_attachment" "monitor_deploy" {
  role       = aws_iam_role.terraform_dev_deployment.name
  policy_arn = aws_iam_policy.monitor_deploy.arn
}

# Keep the sensitive destination out of development workflow plan artifacts.
variable "monitoring_email" {
  type      = string
  sensitive = true
  nullable  = false
  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+[.][^@ ]+$", var.monitoring_email))
    error_message = "An approved operations email address is required."
  }
}

resource "aws_sns_topic" "inspector" {
  name              = local.monitor
  kms_master_key_id = aws_kms_alias.monitor.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow", Principal = { Service = "cloudwatch.amazonaws.com" }, Action = "sns:Publish",
      Resource  = local.monitor_topic,
      Condition = { ArnEquals = { "aws:SourceArn" = local.monitor_alarms } }
    }]
  })
}

resource "aws_sns_topic_subscription" "operations" {
  topic_arn = aws_sns_topic.inspector.arn
  protocol  = "email"
  endpoint  = var.monitoring_email
}
