data "aws_iam_policy_document" "reconciliation_workload" {
  statement {
    sid    = "AllowReconciliationReportUploads"
    effect = "Allow"

    actions = [
      "s3:PutObject"
    ]

    resources = [
      "${aws_s3_bucket.reconciliation.arn}/*"
    ]
  }
}

resource "aws_iam_policy" "reconciliation_workload" {
  name        = "${var.project_name}-${var.environment}-reconciliation-workload"
  description = "Least privilege permissions for reconciliation report uploads"

  policy = data.aws_iam_policy_document.reconciliation_workload.json

  tags = {
    Component = "PaymentReconciliation"
    Purpose   = "WorkloadIdentity"
  }
}