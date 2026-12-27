data "aws_caller_identity" "current" {}

locals {
  reconciliation_bucket_name = "${var.project_name}-${var.environment}-reconciliation-reports-${data.aws_caller_identity.current.account_id}"

  eks_node_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.project_name}-${var.environment}-eks-node-role"

  eks_cni_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.project_name}-${var.environment}-eks-cni-role"

  eks_cluster_arn = "arn:aws:eks:${var.aws_region}:${data.aws_caller_identity.current.account_id}:cluster/${var.project_name}-${var.environment}-eks"

}

data "aws_iam_policy_document" "s3_endpoint" {
  statement {
    sid    = "AllowApprovedReportUploads"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["s3:PutObject"]

    resources = [
      "arn:aws:s3:::${local.reconciliation_bucket_name}/*"
    ]
  }

  statement {
    sid    = "AllowECRImageLayerDownloads"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "s3:GetObject"
    ]

    resources = [
      "arn:aws:s3:::prod-${var.aws_region}-starport-layer-bucket/*"
    ]
  }
}

data "aws_iam_policy_document" "ecr_endpoint" {
  statement {
    sid    = "AllowRegistryAuthentication"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "ecr:GetAuthorizationToken"
    ]

    resources = ["*"]
    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"

      values = var.enable_sigstore_admission ? [local.eks_node_role_arn, local.verifier_arn] : [local.eks_node_role_arn]
    }
  }

  statement {
    sid    = "AllowContainerImagePulls"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer"
    ]

    resources = ["*"]

    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"

      values = [
        local.eks_node_role_arn
      ]
    }
  }

  dynamic "statement" {
    for_each = var.enable_sigstore_admission ? [true] : []
    content {
      sid = "AllowFixtureSignatureReads"
      principals {
        type        = "*"
        identifiers = ["*"]
      }
      actions   = local.verifier_actions
      resources = [local.fixture_arn]
      condition {
        test     = "ArnEquals"
        variable = "aws:PrincipalArn"
        values   = [local.verifier_arn]
      }
    }
  }
}

data "aws_iam_policy_document" "ec2_endpoint" {
  statement {
    sid    = "AllowNetworkDiscovery"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "ec2:DescribeInstances",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeSubnets",
      "ec2:DescribeTags",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeVpcs",
      "ec2:DescribeRouteTables",
      "ec2:DescribeVolumes"
    ]

    resources = ["*"]
    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"

      values = [
        local.eks_node_role_arn,
        local.eks_cni_role_arn
      ]
    }
  }

  statement {
    sid    = "AllowPodNetworkManagement"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "ec2:AssignPrivateIpAddresses",
      "ec2:UnassignPrivateIpAddresses",
      "ec2:AttachNetworkInterface",
      "ec2:DetachNetworkInterface",
      "ec2:CreateNetworkInterface",
      "ec2:DeleteNetworkInterface",
      "ec2:ModifyNetworkInterfaceAttribute",
      "ec2:CreateTags"
    ]

    resources = ["*"]
    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"

      values = [
        local.eks_cni_role_arn
      ]
    }
  }
}

data "aws_iam_policy_document" "eks_auth_endpoint" {
  statement {
    sid    = "AllowPodIdentityCredentialRetrieval"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "eks-auth:AssumeRoleForPodIdentity"
    ]

    resources = [
      local.eks_cluster_arn
    ]

    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"

      values = [
        local.eks_node_role_arn
      ]
    }
  }
}