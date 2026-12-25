locals {
  dev_planning_role_name = "nexora-commerce-terraform-dev-planning-role"

  github_main_subject = "repo:oris-96@55307629/nexora-commerce@1498451175:ref:refs/heads/main"

  github_dev_environment_subject = "repo:oris-96@55307629/nexora-commerce@1498451175:environment:dev"
}

data "aws_iam_policy_document" "dev_planning_trust" {
  #checkov:skip=CKV_AWS_358:SEC-EX-008 Installed scanner repository regex rejects GitHub immutable owner IDs. Exact repository identity, main branch and STS audience are enforced.

  statement {
    sid     = "AllowGitHubMainBranch"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type = "Federated"

      identifiers = [
        "arn:aws:iam::${local.deployment_account_id}:oidc-provider/token.actions.githubusercontent.com"
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.github_main_subject]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "dev_planning" {
  name               = local.dev_planning_role_name
  assume_role_policy = data.aws_iam_policy_document.dev_planning_trust.json

  tags = {
    Project     = "nexora-commerce"
    Environment = "dev"
    ManagedBy   = "Terraform"
    Purpose     = "InfrastructurePlanning"
  }
}

locals {
  planning_state_bucket_arn = "arn:aws:s3:::nexora-commerce-tfstate-${local.deployment_account_id}-us-east-1"

  planning_state_object_arn = "${local.planning_state_bucket_arn}/dev/terraform.tfstate"

  planning_lock_object_arn = "${local.planning_state_object_arn}.tflock"
}

data "aws_iam_policy_document" "dev_planning" {

  statement {
    sid       = "ListDevelopmentState"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [local.planning_state_bucket_arn]

    condition {
      test     = "StringEquals"
      variable = "s3:prefix"
      values   = ["dev/terraform.tfstate"]
    }
  }

  statement {
    sid       = "ReadDevelopmentState"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = [local.planning_state_object_arn]
  }

  statement {
    sid    = "ManageDevelopmentStateLock"
    effect = "Allow"

    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]

    resources = [local.planning_lock_object_arn]
  }

  statement {
    sid    = "DecryptDevelopmentStateAndLock"
    effect = "Allow"

    actions = ["kms:Decrypt"]

    resources = [
      aws_kms_key.this["terraform-state"].arn
    ]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["s3.us-east-1.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:s3:arn"

      values = [
        local.planning_state_object_arn,
        local.planning_lock_object_arn
      ]
    }
  }

  statement {
    sid    = "EncryptDevelopmentStateLock"
    effect = "Allow"

    actions = ["kms:GenerateDataKey"]

    resources = [
      aws_kms_key.this["terraform-state"].arn
    ]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["s3.us-east-1.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = [local.planning_lock_object_arn]
    }
  }

  statement {
    sid       = "ReadNetworkInfrastructure"
    effect    = "Allow"
    actions   = ["ec2:Describe*"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = ["us-east-1"]
    }
  }

  statement {
    sid    = "ReadApprovedEncryptionKeys"
    effect = "Allow"

    actions = ["kms:DescribeKey"]

    resources = [
      for key in aws_kms_key.this : key.arn
    ]
  }

  statement {
    sid    = "ReadApprovedFlowLogsRole"
    effect = "Allow"

    actions = [
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListRoleTags"
    ]

    resources = [local.dev_flow_logs_role_arn]
  }

  statement {
    sid    = "ReadApprovedReconciliationPolicy"
    effect = "Allow"

    actions = [
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListPolicyVersions",
      "iam:ListPolicyTags"
    ]

    resources = [local.dev_reconciliation_policy_arn]
  }

  statement {
    sid    = "ReadReconciliationBucketConfiguration"
    effect = "Allow"

    actions = [
      "s3:ListBucket",
      "s3:GetBucket*",
      "s3:GetEncryptionConfiguration",
      "s3:GetLifecycleConfiguration",
      "s3:GetReplicationConfiguration",
      "s3:GetAccelerateConfiguration"
    ]

    resources = [local.dev_reconciliation_bucket_arn]
  }

  statement {
    sid    = "DiscoverLogGroups"
    effect = "Allow"

    actions   = ["logs:DescribeLogGroups"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = ["us-east-1"]
    }
  }

  statement {
    sid    = "ReadApprovedLogGroupTags"
    effect = "Allow"

    actions = [
      "logs:ListTagsForResource",
      "logs:ListTagsLogGroup"
    ]

    resources = [
      local.dev_flow_logs_group_arn,
      "${local.dev_flow_logs_group_arn}:*"
    ]
  }


  statement {
    sid    = "ReadApprovedEKSPolicies"
    effect = "Allow"

    actions = [
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListPolicyVersions"
    ]

    resources = distinct(concat(
      flatten(values(local.eks_approved_role_policies)),
      values(local.eks_permissions_boundaries)
    ))
  }

  statement {
    sid    = "ReadApprovedECRRepositories"
    effect = "Allow"

    actions = [
      "ecr:DescribeRepositories",
      "ecr:GetLifecyclePolicy",
      "ecr:ListTagsForResource"
    ]

    resources = local.dev_ecr_repository_arns
  }

}

resource "aws_iam_policy" "dev_planning" {
  name   = "nexora-commerce-terraform-dev-planning"
  policy = data.aws_iam_policy_document.dev_planning.json
}

resource "aws_iam_role_policy_attachment" "dev_planning" {
  role       = aws_iam_role.dev_planning.name
  policy_arn = aws_iam_policy.dev_planning.arn
}

output "dev_planning_role_arn" {
  value = aws_iam_role.dev_planning.arn
}