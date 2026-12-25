locals {
  encryption_keys = {
    terraform-state = {
      description = "Encryption key for Terraform remote state"
      environment = "shared"
    }

    dev-reconciliation = {
      description = "Encryption key for payment reconciliation reports"
      environment = "dev"
    }

    dev-flow-logs = {
      description = "Encryption key for development network telemetry"
      environment = "dev"
    }

    dev-eks = {
      environment = "dev"
      description = "Nexora Commerce EKS API data encryption"
    }

    "dev-ecr" = {
      environment = "dev"
      description = "Nexora Commerce Iamge repository encryption"
    }
  }
}



resource "aws_kms_key" "this" {
  for_each = local.encryption_keys

  description             = each.value.description
  deletion_window_in_days = 30
  enable_key_rotation     = true

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name               = "nexora-commerce-${each.key}"
    Project            = "nexora-commerce"
    Environment        = each.value.environment
    Component          = "Encryption"
    DataClassification = "Confidential"
    ManagedBy          = "Terraform"
  }
}

resource "aws_kms_alias" "this" {
  for_each = local.encryption_keys

  name          = "alias/nexora-commerce-${each.key}"
  target_key_id = aws_kms_key.this[each.key].key_id
}

data "aws_iam_policy_document" "flow_logs_kms" {

  #checkov:skip=CKV_AWS_356:SEC-EX-007 - KMS key policy wildcard applies only to the attached key.
  #checkov:skip=CKV_AWS_111:SEC-EX-007 - Account IAM delegation retained for governed key administration.
  #checkov:skip=CKV_AWS_109:SEC-EX-007 - Account-level key administration delegation is intentional.
  statement {
    sid    = "EnableAccountIAMPermissions"
    effect = "Allow"

    principals {
      type = "AWS"

      identifiers = [
        "arn:aws:iam::${local.deployment_account_id}:root"
      ]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "AllowCloudWatchLogsEncryption"
    effect = "Allow"

    principals {
      type = "Service"

      identifiers = [
        "logs.${local.dev_deployment_region}.amazonaws.com"
      ]
    }

    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey"
    ]

    resources = ["*"]

    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"

      values = [
        local.dev_flow_logs_group_arn
      ]
    }
  }
}

resource "aws_kms_key_policy" "flow_logs" {
  key_id = aws_kms_key.this["dev-flow-logs"].id
  policy = data.aws_iam_policy_document.flow_logs_kms.json
}

data "aws_iam_policy_document" "account_kms_delegation" {
  #checkov:skip=CKV_AWS_356:SEC-EX-007 - KMS key policy applies only to its attached key.
  #checkov:skip=CKV_AWS_111:SEC-EX-007 - Account IAM delegation for governed key administration.
  #checkov:skip=CKV_AWS_109:SEC-EX-007 - Intentional account-level key administration delegation.

  statement {
    sid    = "EnableAccountIAMPermissions"
    effect = "Allow"

    principals {
      type = "AWS"

      identifiers = [
        "arn:aws:iam::${local.deployment_account_id}:root"
      ]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }
}

resource "aws_kms_key_policy" "account_delegation" {
  for_each = toset([
    "terraform-state",
    "dev-reconciliation",
    "dev-eks",
    "dev-ecr"
  ])

  key_id = aws_kms_key.this[each.key].id
  policy = data.aws_iam_policy_document.account_kms_delegation.json

  bypass_policy_lockout_safety_check = false
}