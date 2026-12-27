locals {
  eks_role_prefix = "nexora-commerce-dev-eks"

  eks_role_arns = {
    for role in ["cluster", "node", "cni"] :
    role => "arn:aws:iam::${local.deployment_account_id}:role/${local.eks_role_prefix}-${role}-role"
  }

  eks_approved_role_policies = {
    cluster = [
      local.eks_cluster_policy_arn
    ]

    node = [
      local.eks_worker_policy_arn,
      local.eks_ecr_policy_arn
    ]

    cni = [
      local.eks_cni_policy_arn
    ]
  }

  eks_role_services = {
    cluster = "eks.amazonaws.com"
    node    = "eks.amazonaws.com"
    cni     = "pods.eks.amazonaws.com"
  }
}

data "aws_iam_policy_document" "eks_identity_deployment" {
  # Association lifecycle on this cluster is already granted by eks_platform_deployment.
  dynamic "statement" {
    for_each = var.enable_sigstore_admission ? [true] : []
    content {
      sid       = "PassOnlySigstoreReaderToPodIdentity"
      actions   = ["iam:PassRole"]
      resources = [local.verifier_arn]
      condition {
        test     = "StringEquals"
        variable = "iam:PassedToService"
        values   = ["pods.eks.amazonaws.com"]
      }
    }
  }

  dynamic "statement" {
    for_each = local.eks_role_arns

    content {
      sid    = "Create${title(statement.key)}Role"
      effect = "Allow"

      actions = [
        "iam:CreateRole"
      ]

      resources = [statement.value]

      condition {
        test     = "StringEquals"
        variable = "iam:PermissionsBoundary"

        values = [
          local.eks_permissions_boundaries[statement.key]
        ]
      }
    }
  }

  statement {
    sid    = "ManageApprovedEKSRoles"
    effect = "Allow"

    actions = [
      "iam:GetRole",
      "iam:DeleteRole",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:UpdateRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:ListRoleTags",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies"
    ]

    resources = values(local.eks_role_arns)
  }

  dynamic "statement" {
    for_each = local.eks_approved_role_policies

    content {
      sid    = "Manage${title(statement.key)}PolicyAttachments"
      effect = "Allow"

      actions = [
        "iam:AttachRolePolicy",
        "iam:DetachRolePolicy"
      ]

      resources = [
        local.eks_role_arns[statement.key]
      ]

      condition {
        test     = "ArnEquals"
        variable = "iam:PolicyARN"
        values   = statement.value
      }
    }
  }

  dynamic "statement" {
    for_each = local.eks_role_services

    content {
      sid    = "Pass${title(statement.key)}Role"
      effect = "Allow"

      actions = [
        "iam:PassRole"
      ]

      resources = [
        local.eks_role_arns[statement.key]
      ]

      condition {
        test     = "StringEquals"
        variable = "iam:PassedToService"
        values   = [statement.value]
      }
    }
  }

  statement {
    sid    = "ProtectEKSNodeBoundary"
    effect = "Deny"

    actions = [
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
      "iam:DeletePolicy"
    ]

    resources = [
      aws_iam_policy.eks_node_boundary.arn
    ]
  }

  statement {
    sid    = "ReadApprovedEKSServiceLinkedRoles"
    effect = "Allow"

    actions = [
      "iam:GetRole"
    ]

    resources = [
      "arn:aws:iam::416716458292:role/aws-service-role/eks.amazonaws.com/AWSServiceRoleForAmazonEKS",
      "arn:aws:iam::416716458292:role/aws-service-role/eks-nodegroup.amazonaws.com/AWSServiceRoleForAmazonEKSNodegroup",
      "arn:aws:iam::416716458292:role/aws-service-role/autoscaling.amazonaws.com/AWSServiceRoleForAutoScaling"
    ]
  }
}

resource "aws_iam_policy" "eks_identity_deployment" {
  name   = "nexora-commerce-dev-eks-identity-deployment"
  policy = data.aws_iam_policy_document.eks_identity_deployment.json
}

resource "aws_iam_role_policy_attachment" "eks_identity_deployment" {
  role       = "nexora-commerce-terraform-dev-deployment-role"
  policy_arn = aws_iam_policy.eks_identity_deployment.arn
}

