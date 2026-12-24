locals {
  eks_cluster_policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"

  eks_worker_policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"

  eks_ecr_policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"

  eks_cni_policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

data "aws_iam_policy_document" "eks_node_boundary" {
  statement {
    sid    = "AllowWorkerNodeDiscovery"
    effect = "Allow"

    actions = [
      "ec2:DescribeInstances",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeRouteTables",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeSubnets",
      "ec2:DescribeVolumes",
      "ec2:DescribeVolumesModifications",
      "ec2:DescribeVpcs"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = ["us-east-1"]
    }
  }

  statement {
    sid    = "AllowApprovedClusterDiscovery"
    effect = "Allow"

    actions = [
      "eks:DescribeCluster"
    ]

    resources = [
      "arn:aws:eks:us-east-1:${local.deployment_account_id}:cluster/nexora-commerce-dev-eks"
    ]
  }

  statement {
    sid    = "AllowRegistryAuthentication"
    effect = "Allow"

    actions = [
      "ecr:GetAuthorizationToken"
    ]

    resources = ["*"]
  }

  statement {
    sid    = "AllowImageRetrieval"
    effect = "Allow"

    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer"
    ]

    resources = [
      "arn:aws:ecr:us-east-1:*:repository/*"
    ]
  }

  statement {
    sid    = "AllowClusterPodIdentity"
    effect = "Allow"

    actions = [
      "eks-auth:AssumeRoleForPodIdentity"
    ]

    resources = [
      "arn:aws:eks:us-east-1:${local.deployment_account_id}:cluster/nexora-commerce-dev-eks"
    ]
  }
}

resource "aws_iam_policy" "eks_node_boundary" {
  name   = "nexora-commerce-dev-eks-node-boundary"
  policy = data.aws_iam_policy_document.eks_node_boundary.json

  tags = {
    Component = "EKSIdentity"
    Purpose   = "PermissionsBoundary"
  }
}

locals {
  eks_permissions_boundaries = {
    cluster = local.eks_cluster_policy_arn
    node    = aws_iam_policy.eks_node_boundary.arn
    cni     = local.eks_cni_policy_arn
  }
}

output "eks_permissions_boundary_arns" {
  value = local.eks_permissions_boundaries
}