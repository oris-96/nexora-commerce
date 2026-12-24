resource "aws_eks_access_entry" "this" {
  for_each = var.access_entries

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value.principal_arn
  type          = "STANDARD"

  tags = local.common_tags
}

resource "aws_eks_access_policy_association" "this" {
  for_each = var.access_entries

  cluster_name = aws_eks_cluster.this.name

  principal_arn = (
    aws_eks_access_entry.this[each.key].principal_arn
  )

  policy_arn = each.value.policy_arn

  access_scope {
    type = "cluster"
  }
}