resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name = "/aws/vpc/${var.project_name}/${var.environment}/flow-logs"

  retention_in_days = 30

  tags = {
    Component          = "NetworkSecurity"
    Purpose            = "ThreatDetection"
    DataClassification = "Confidential"
  }
}

data "aws_iam_policy_document" "flow_logs_trust" {
  statement {
    sid     = "AllowVPCFlowLogs"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"

      values = [
        "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*"
      ]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name = "${var.project_name}-${var.environment}-vpc-flow-logs"

  assume_role_policy = data.aws_iam_policy_document.flow_logs_trust.json

  tags = {
    Component = "NetworkSecurity"
    Purpose   = "LogDelivery"
  }
}

data "aws_iam_policy_document" "flow_logs_delivery" {
  statement {
    sid    = "AllowLogStreamDelivery"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]

    resources = [
      aws_cloudwatch_log_group.vpc_flow_logs.arn,
      "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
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

resource "aws_iam_role_policy" "flow_logs_delivery" {
  name = "vpc-flow-logs-delivery"
  role = aws_iam_role.vpc_flow_logs.id

  policy = data.aws_iam_policy_document.flow_logs_delivery.json
}

resource "aws_flow_log" "vpc" {
  vpc_id = module.vpc.vpc_id

  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
  max_aggregation_interval = 60

  log_format = join(" ", [
    "$${version}",
    "$${account-id}",
    "$${vpc-id}",
    "$${subnet-id}",
    "$${instance-id}",
    "$${interface-id}",
    "$${srcaddr}",
    "$${dstaddr}",
    "$${srcport}",
    "$${dstport}",
    "$${protocol}",
    "$${packets}",
    "$${bytes}",
    "$${start}",
    "$${end}",
    "$${action}",
    "$${log-status}",
    "$${tcp-flags}",
    "$${pkt-srcaddr}",
    "$${pkt-dstaddr}",
    "$${flow-direction}",
    "$${traffic-path}",
    "$${pkt-src-aws-service}",
    "$${pkt-dst-aws-service}"
  ])

  depends_on = [
    aws_iam_role_policy.flow_logs_delivery
  ]

  tags = {
    Name      = "${var.project_name}-${var.environment}-vpc-flow-logs"
    Component = "NetworkSecurity"
    Purpose   = "ThreatDetection"
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name = "${var.project_name}-${var.environment}-vpc-flow-logs"

  assume_role_policy = data.aws_iam_policy_document.flow_logs_trust.json

  permissions_boundary = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/nexora-commerce-dev-flow-logs-boundary"

  tags = {
    Component = "NetworkSecurity"
    Purpose   = "LogDelivery"
  }
}