locals {
  dev_ecr_repository_names = toset([
    "payment-service",
    "order-service",
    "reconciliation-worker",
    "security-validation"
  ])

  dev_ecr_repository_arns = [
    for name in local.dev_ecr_repository_names :
    "arn:aws:ecr:us-east-1:${data.aws_caller_identity.current.account_id}:repository/${var.project_name}/${name}"
  ]
}

data "aws_iam_policy_document" "dev_ecr_deployment" {
  # No image push, repository deletion, lifecycle deletion or mutable tag updates.
  dynamic "statement" {
    for_each = var.enable_sigstore_admission ? [true] : []
    content {
      sid = "ProvisionAdmissionMirrors"
      actions = [
        "ecr:CreateRepository", "ecr:DescribeRepositories", "ecr:ListTagsForResource",
        "ecr:TagResource", "ecr:PutLifecyclePolicy", "ecr:GetLifecyclePolicy"
      ]
      resources = local.mirror_repositories
    }
  }

  statement {
    sid    = "ManageApprovedRepositories"
    effect = "Allow"

    actions = [
      "ecr:CreateRepository",
      "ecr:DeleteRepository",
      "ecr:DescribeRepositories",
      "ecr:PutImageScanningConfiguration",
      "ecr:PutImageTagMutability",
      "ecr:PutLifecyclePolicy",
      "ecr:GetLifecyclePolicy",
      "ecr:DeleteLifecyclePolicy",
      "ecr:ListTagsForResource",
      "ecr:TagResource",
      "ecr:UntagResource"
    ]

    resources = local.dev_ecr_repository_arns
  }

  statement {
    sid    = "DescribeApprovedECRKey"
    effect = "Allow"

    actions = [
      "kms:DescribeKey"
    ]

    resources = [
      aws_kms_key.this["dev-ecr"].arn
    ]
  }

  statement {
    sid    = "CreateApprovedECRKeyGrants"
    effect = "Allow"

    actions = [
      "kms:CreateGrant"
    ]

    resources = [
      aws_kms_key.this["dev-ecr"].arn
    ]

    condition {
      test     = "Bool"
      variable = "kms:GrantIsForAWSResource"
      values   = ["true"]
    }
  }

  statement {
    sid    = "RetireApprovedECRKeyGrants"
    effect = "Allow"

    actions = [
      "kms:RetireGrant"
    ]

    resources = [
      aws_kms_key.this["dev-ecr"].arn
    ]
  }
}

resource "aws_iam_policy" "dev_ecr_deployment" {
  name        = "${var.project_name}-dev-ecr-deployment"
  description = "Manage approved development ECR repositories"
  policy      = data.aws_iam_policy_document.dev_ecr_deployment.json
}

resource "aws_iam_role_policy_attachment" "dev_ecr_deployment" {
  role       = aws_iam_role.terraform_dev_deployment.name
  policy_arn = aws_iam_policy.dev_ecr_deployment.arn
}