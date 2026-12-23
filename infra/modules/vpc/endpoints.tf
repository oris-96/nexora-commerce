data "aws_region" "current" {}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  policy            = var.s3_endpoint_policy

  route_table_ids = [
    for route_table in aws_route_table.private :
    route_table.id
  ]

  tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Name        = "${var.project_name}-${var.environment}-s3-endpoint"
  })
}

data "aws_iam_policy_document" "s3_endpoint" {
  statement {
    sid    = "AllowApprovedReportUploads"
    effect = "Allow"

    # Implement principals
    principals {
      type        = "*"
      identifiers = ["*"]
    }

    # Implement actions
    actions = [
      "s3:PutObject",
    ]

    # Implement resources
    resources = [
      "arn:aws:s3:::${var.project_name}-reconciliation-reports/*",
    ]
  }
}