resource "aws_s3_bucket" "audit_logs" {

  #checkov:skip=CKV_AWS_18:SEC-EX-004 - Dedicated terminal audit log destination; avoid recursive access logging.

  #checkov:skip=CKV_AWS_145:SEC-EX-005 - SSE-S3 retained for server access log delivery compatibility.

  #checkov:skip=CKV_AWS_144:SEC-EX-003 - Single-region development disaster recovery exception.

  #checkov:skip=CKV2_AWS_62:SEC-EX-006 - Passive audit destination; event-driven processing is not currently required.

  bucket = "nexora-commerce-audit-logs-${local.deployment_account_id}-${local.dev_deployment_region}"

  force_destroy = false

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Project            = "nexora-commerce"
    Environment        = "shared"
    Component          = "SecurityAudit"
    DataClassification = "Confidential"
    ManagedBy          = "Terraform"
  }
}

resource "aws_s3_bucket_public_access_block" "audit_logs" {
  bucket = aws_s3_bucket.audit_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "audit_logs" {
  bucket = aws_s3_bucket.audit_logs.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "audit_logs" {
  bucket = aws_s3_bucket.audit_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "audit_logs" {
  bucket = aws_s3_bucket.audit_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "audit_logs" {
  bucket = aws_s3_bucket.audit_logs.id

  depends_on = [
    aws_s3_bucket_versioning.audit_logs
  ]

  rule {
    id     = "audit-log-retention"
    status = "Enabled"

    filter {}

    expiration {
      days = 90
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "audit_logs" {
  statement {
    sid    = "AllowS3ServerAccessLogDelivery"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    actions = ["s3:PutObject"]

    resources = [
      "${aws_s3_bucket.audit_logs.arn}/terraform-state/*"
    ]

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"

      values = [
        aws_s3_bucket.terraform_state_bucket.arn
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.deployment_account_id]
    }
  }

  statement {
    sid    = "AllowPlanLogDelivery"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    actions = ["s3:PutObject"]

    resources = [
      "${aws_s3_bucket.audit_logs.arn}/terraform-plans/*"
    ]

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"

      values = [
        local.plan_bucket
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.deployment_account_id]
    }
  }

  statement {
    sid    = "AllowReconciliationLogDelivery"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    actions = ["s3:PutObject"]

    resources = [
      "${aws_s3_bucket.audit_logs.arn}/reconciliation/*"
    ]

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [local.dev_reconciliation_bucket_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.deployment_account_id]
    }
  }

  statement {
    sid    = "EnforceSSLOnly"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["s3:*"]

    resources = [
      aws_s3_bucket.audit_logs.arn,
      "${aws_s3_bucket.audit_logs.arn}/*"
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "audit_logs" {
  bucket = aws_s3_bucket.audit_logs.id
  policy = data.aws_iam_policy_document.audit_logs.json

  depends_on = [
    aws_s3_bucket_public_access_block.audit_logs
  ]
}

resource "aws_s3_bucket_logging" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state_bucket.id

  target_bucket = aws_s3_bucket.audit_logs.id
  target_prefix = "terraform-state/"

  depends_on = [
    aws_s3_bucket_policy.audit_logs
  ]
}