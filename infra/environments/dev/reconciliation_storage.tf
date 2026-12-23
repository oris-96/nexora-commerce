resource "aws_s3_bucket" "reconciliation" {
  #checkov:skip=CKV_AWS_144:SEC-EX-003 - Single-region development environment; cross-region disaster recovery deferred pending DR requirements.
  bucket        = local.reconciliation_bucket_name
  force_destroy = false

  tags = {
    Name               = local.reconciliation_bucket_name
    Component          = "PaymentReconciliation"
    DataClassification = "Confidential"
  }
}

resource "aws_s3_bucket_public_access_block" "reconciliation" {
  bucket = aws_s3_bucket.reconciliation.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "reconciliation" {
  bucket = aws_s3_bucket.reconciliation.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "reconciliation" {
  bucket = aws_s3_bucket.reconciliation.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "reconciliation" {
  bucket = aws_s3_bucket.reconciliation.id

  rule {
    bucket_key_enabled = false

    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = "arn:aws:kms:us-east-1:416716458292:key/3c5f370c-58da-4b78-bc7b-cd58b25d731e"
    }
  }
}

data "aws_iam_policy_document" "reconciliation_bucket" {
  statement {
    sid    = "EnforceSSLOnly"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["s3:*"]

    resources = [
      aws_s3_bucket.reconciliation.arn,
      "${aws_s3_bucket.reconciliation.arn}/*"
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  statement {
    sid    = "DenyObjectAccessOutsideApprovedEndpoint"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "s3:GetObject*",
      "s3:PutObject*",
      "s3:DeleteObject*"
    ]

    resources = [
      "${aws_s3_bucket.reconciliation.arn}/*"
    ]

    condition {
      test     = "StringNotEquals"
      variable = "aws:SourceVpce"
      values   = [module.vpc.s3_endpoint_id]
    }
  }
}

resource "aws_s3_bucket_policy" "reconciliation" {
  bucket = aws_s3_bucket.reconciliation.id
  policy = data.aws_iam_policy_document.reconciliation_bucket.json

  depends_on = [
    aws_s3_bucket_public_access_block.reconciliation
  ]
}

resource "aws_s3_bucket_lifecycle_configuration" "reconciliation" {
  bucket = aws_s3_bucket.reconciliation.id

  rule {
    id     = "manage-report-retention"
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

resource "aws_s3_bucket_notification" "reconciliation" {
  bucket      = aws_s3_bucket.reconciliation.id
  eventbridge = true
}

resource "aws_s3_bucket_logging" "reconciliation" {
  bucket = aws_s3_bucket.reconciliation.id

  target_bucket = "nexora-commerce-audit-logs-${data.aws_caller_identity.current.account_id}-${var.aws_region}"

  target_prefix = "reconciliation/"
}