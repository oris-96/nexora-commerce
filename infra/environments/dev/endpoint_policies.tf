data "aws_caller_identity" "current" {}

locals {
  reconciliation_bucket_name = "${var.project_name}-${var.environment}-reconciliation-reports-${data.aws_caller_identity.current.account_id}"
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
}