resource "aws_eks_pod_identity_association" "vpc_cni" {
  cluster_name    = aws_eks_cluster.this.name
  namespace       = "kube-system"
  service_account = "aws-node"
  role_arn        = var.vpc_cni_role_arn

  tags = local.common_tags
}

locals {
  system_addons = {
    "vpc-cni"                = var.addon_versions.vpc_cni
    "kube-proxy"             = var.addon_versions.kube_proxy
    "eks-pod-identity-agent" = var.addon_versions.pod_identity_agent
  }
}

resource "aws_eks_addon" "system" {
  for_each = local.system_addons

  cluster_name  = aws_eks_cluster.this.name
  addon_name    = each.key
  addon_version = each.value

  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"

  depends_on = [
    aws_eks_pod_identity_association.vpc_cni
  ]

  tags = local.common_tags
}

resource "aws_eks_addon" "coredns" {
  cluster_name  = aws_eks_cluster.this.name
  addon_name    = "coredns"
  addon_version = var.addon_versions.coredns

  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"

  depends_on = [
    aws_eks_node_group.this,
    aws_eks_addon.system
  ]

  tags = local.common_tags
}