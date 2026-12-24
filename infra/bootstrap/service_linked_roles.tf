resource "aws_iam_service_linked_role" "eks" {
  for_each = toset([
    "eks.amazonaws.com",
    "eks-nodegroup.amazonaws.com",
    "autoscaling.amazonaws.com"
  ])

  aws_service_name = each.value

  lifecycle {
    prevent_destroy = true
  }
}