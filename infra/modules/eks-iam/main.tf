locals {
  name_prefix = "${var.project_name}-${var.environment}"

  roles = {
    cluster = {
      service = "eks.amazonaws.com"
      actions = ["sts:AssumeRole"]
    }

    node = {
      service = "ec2.amazonaws.com"
      actions = ["sts:AssumeRole"]
    }

    cni = {
      service = "pods.eks.amazonaws.com"

      actions = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }
  }

  common_tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Component   = "EKSIdentity"
  })
}

data "aws_iam_policy_document" "trust" {
  for_each = local.roles

  statement {
    effect  = "Allow"
    actions = each.value.actions

    principals {
      type        = "Service"
      identifiers = [each.value.service]
    }

    dynamic "condition" {
      for_each = each.key == "cni" ? {
        "kubernetes-namespace"       = "kube-system"
        "kubernetes-service-account" = "aws-node"
        "eks-cluster-name"           = "${local.name_prefix}-eks"
      } : {}

      content {
        test     = "StringEquals"
        variable = "aws:RequestTag/${condition.key}"
        values   = [condition.value]
      }
    }
  }
}

resource "aws_iam_role" "this" {
  for_each = local.roles

  name = "${local.name_prefix}-eks-${each.key}-role"

  assume_role_policy = (
    data.aws_iam_policy_document.trust[each.key].json
  )

  permissions_boundary = (
    var.permissions_boundary_arns[each.key]
  )

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-eks-${each.key}-role"
  })
}

locals {
  policy_attachments = {
    cluster = {
      role   = "cluster"
      policy = "AmazonEKSClusterPolicy"
    }

    node_worker = {
      role   = "node"
      policy = "AmazonEKSWorkerNodePolicy"
    }

    node_ecr = {
      role   = "node"
      policy = "AmazonEC2ContainerRegistryPullOnly"
    }

    cni = {
      role   = "cni"
      policy = "AmazonEKS_CNI_Policy"
    }
  }
}

resource "aws_iam_role_policy_attachment" "this" {
  for_each = local.policy_attachments

  role = aws_iam_role.this[each.value.role].name

  policy_arn = (
    "arn:aws:iam::aws:policy/${each.value.policy}"
  )
}