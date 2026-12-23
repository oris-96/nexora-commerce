data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "terraform_state_bucket" {
  #checkov:skip=CKV_AWS_144:SEC-EX-003 - Single-region development environment; cross-region disaster recovery deferred pending DR requirements.
  bucket = "${var.project_name}-tfstate-${data.aws_caller_identity.current.account_id}-${var.aws_region}"

  tags = {
    Environment        = "shared"
    Name               = "${var.project_name}-terraform-state"
    DataClassification = "Confidential"
    Purpose            = "TerraformState"
  }

  lifecycle {
    prevent_destroy = true
  }
  force_destroy = false
}

resource "aws_s3_bucket_public_access_block" "deny_public_access" {
  bucket                  = aws_s3_bucket.terraform_state_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "bucket_version" {
  bucket = aws_s3_bucket.terraform_state_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_policy" "terraform_state_policy" {
  bucket = aws_s3_bucket.terraform_state_bucket.id
  policy = data.aws_iam_policy_document.enforce_ssl.json
}

data "aws_iam_policy_document" "enforce_ssl" {
  statement {

    sid    = "EnforceSSLOnly"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.terraform_state_bucket.arn,
      "${aws_s3_bucket.terraform_state_bucket.arn}/*"
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  statement {
    sid    = "DenyDevRoleAccessToBootstrapState"
    effect = "Deny"

    actions = [
      "s3:*"
    ]

    resources = ["${aws_s3_bucket.terraform_state_bucket.arn}/bootstrap/*"]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"

      values = [
        aws_iam_role.terraform_dev_deployment.arn, aws_iam_role.dev_planning.arn
      ]
    }
  }

  statement {
    sid    = "DenyDevRoleBucketPolicyModification"
    effect = "Deny"

    actions = [
      "s3:PutBucketPolicy", "s3:DeleteBucketPolicy"
    ]

    resources = [aws_s3_bucket.terraform_state_bucket.arn]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"

      values = [
        aws_iam_role.terraform_dev_deployment.arn, aws_iam_role.dev_planning.arn
      ]
    }
  }

  statement {
    sid    = "DenyDevRoleListingOutsideApprovedPrefixes"
    effect = "Deny"

    actions = [
      "s3:ListBucket", "s3:ListBucketVersions"
    ]

    condition {
      test     = "StringNotEquals"
      variable = "s3:prefix"

      values = [local.dev_state_key]
    }

    resources = [aws_s3_bucket.terraform_state_bucket.arn]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"

      values = [
        aws_iam_role.terraform_dev_deployment.arn, aws_iam_role.dev_planning.arn
      ]
    }
  }

  statement {
    sid    = "DenyPlanningRoleStateModification"
    effect = "Deny"

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    actions = [
      "s3:PutObject*",
      "s3:DeleteObject*",
      "s3:RestoreObject",
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags"
    ]

    resources = [
      local.planning_state_object_arn
    ]

    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"
      values   = [aws_iam_role.dev_planning.arn]
    }
  }

}

resource "aws_s3_bucket_ownership_controls" "state" {
  bucket = aws_s3_bucket.terraform_state_bucket.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_notification" "terraform_state" {
  bucket      = aws_s3_bucket.terraform_state_bucket.id
  eventbridge = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state_bucket_encryption_at_rest" {
  bucket = aws_s3_bucket.terraform_state_bucket.id

  rule {
    bucket_key_enabled = false

    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this["terraform-state"].arn
    }
  }
}