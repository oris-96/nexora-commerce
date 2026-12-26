locals {
  dev_ecr_publishing_role_name = "nexora-commerce-dev-ecr-publishing-role"

  dev_ecr_publishing_subject = "repo:oris-96@55307629/nexora-commerce@1498451175:environment:ecr-publish-dev"
}

data "aws_iam_policy_document" "dev_ecr_publishing_trust" {
  #checkov:skip=CKV_AWS_358:SEC-EX-010 - Exact immutable GitHub OIDC subject restricted to protected publishing environment.
  statement {
    sid     = "AllowApprovedGitHubPublishingEnvironment"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type = "Federated"

      identifiers = [
        "arn:aws:iam::416716458292:oidc-provider/token.actions.githubusercontent.com"
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.dev_ecr_publishing_subject]
    }
  }
}

resource "aws_iam_role" "dev_ecr_publishing" {
  name = local.dev_ecr_publishing_role_name

  assume_role_policy = data.aws_iam_policy_document.dev_ecr_publishing_trust.json

  max_session_duration = 3600

  tags = {
    Project     = "nexora-commerce"
    Environment = "dev"
    Component   = "SoftwareSupplyChain"
    Purpose     = "ContainerImagePublishing"
    ManagedBy   = "Terraform"
  }
}

data "aws_iam_policy_document" "dev_ecr_publishing" {
  statement {
    sid    = "AuthenticateToECR"
    effect = "Allow"

    actions = [
      "ecr:GetAuthorizationToken"
    ]

    resources = ["*"]
  }

  statement {
    sid    = "PublishApprovedApplicationImages"
    effect = "Allow"

    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage"
    ]

    resources = [
      "arn:aws:ecr:us-east-1:416716458292:repository/nexora-commerce/payment-service",
      "arn:aws:ecr:us-east-1:416716458292:repository/nexora-commerce/order-service",
      "arn:aws:ecr:us-east-1:416716458292:repository/nexora-commerce/reconciliation-worker",
      "arn:aws:ecr:us-east-1:416716458292:repository/nexora-commerce/security-validation"
    ]
  }

  statement {
    sid    = "ReadApprovedApplicationImages"
    effect = "Allow"

    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:DescribeImages",
      "ecr:DescribeImageScanFindings"
    ]

    resources = [
      "arn:aws:ecr:us-east-1:416716458292:repository/nexora-commerce/payment-service",
      "arn:aws:ecr:us-east-1:416716458292:repository/nexora-commerce/order-service",
      "arn:aws:ecr:us-east-1:416716458292:repository/nexora-commerce/reconciliation-worker",
      "arn:aws:ecr:us-east-1:416716458292:repository/nexora-commerce/security-validation"
    ]
  }
}

resource "aws_iam_policy" "dev_ecr_publishing" {
  name        = "nexora-commerce-dev-ecr-publishing"
  description = "Publish and inspect approved development application images"

  policy = data.aws_iam_policy_document.dev_ecr_publishing.json
}

resource "aws_iam_role_policy_attachment" "dev_ecr_publishing" {
  role       = aws_iam_role.dev_ecr_publishing.name
  policy_arn = aws_iam_policy.dev_ecr_publishing.arn
}

output "dev_ecr_publishing_role_arn" {
  description = "GitHub Actions ECR publishing role ARN"
  value       = aws_iam_role.dev_ecr_publishing.arn
}