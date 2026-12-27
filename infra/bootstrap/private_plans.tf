locals {
  plan_name    = "nexora-commerce-tfplans-${local.deployment_account_id}-us-east-1"
  plan_bucket  = "arn:aws:s3:::${local.plan_name}"
  plan_objects = "${local.plan_bucket}/plans/oris-96/nexora-commerce/infra/environments/dev/*/*/*/tfplan"
  transfer = {
    upload   = { role = local.dev_planning_role_name, s3 = "s3:PutObject", kms = "kms:GenerateDataKey" }
    retrieve = { role = aws_iam_role.terraform_dev_deployment.name, s3 = "s3:GetObjectVersion", kms = "kms:Decrypt" }
  }
}

resource "aws_kms_key" "plans" {
  description = "Short lived reviewed development plans"
  # Delegate key administration to account IAM. Crypto permissions require
  # both an identity grant and S3 access to a plan under this exact prefix.
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "BootstrapAdministration"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${local.deployment_account_id}:root" }
        Action = [
          "kms:DescribeKey", "kms:GetKeyPolicy", "kms:PutKeyPolicy", "kms:ListKeyPolicies",
          "kms:GetKeyRotationStatus", "kms:EnableKeyRotation", "kms:ListResourceTags",
          "kms:TagResource", "kms:UntagResource", "kms:UpdateKeyDescription", "kms:EnableKey"
        ]
        Resource = "*"
      },
      {
        Sid       = "PlanObjectCryptography"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${local.deployment_account_id}:root" }
        Action    = ["kms:GenerateDataKey", "kms:Decrypt"]
        Resource  = "*"
        Condition = {
          StringEquals = { "kms:ViaService" = "s3.us-east-1.amazonaws.com" }
          StringLike   = { "kms:EncryptionContext:aws:s3:arn" = local.plan_objects }
        }
      }
    ]
  })
  enable_key_rotation     = true
  deletion_window_in_days = 30
  lifecycle { prevent_destroy = true }
}

output "plan_kms_key_arn" {
  value = aws_kms_key.plans.arn
}

resource "aws_s3_bucket" "plans" {
  #checkov:skip=CKV_AWS_144:SEC-EX-011 - Owner approved single-region temporary dev plans only. Regenerate after loss. Review 2027-03-15.
  bucket        = local.plan_name
  force_destroy = false
  tags          = { DataClassification = "Confidential", Purpose = "TemporaryTerraformPlans" }
  lifecycle { prevent_destroy = true }
}

resource "aws_s3_bucket_public_access_block" "plans" {
  bucket                  = aws_s3_bucket.plans.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "plans" {
  bucket = aws_s3_bucket.plans.id
  rule { object_ownership = "BucketOwnerEnforced" }
}

resource "aws_s3_bucket_versioning" "plans" {
  bucket = aws_s3_bucket.plans.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "plans" {
  bucket = aws_s3_bucket.plans.id
  rule {
    # Bind KMS to the object path rather than a bucket-wide context.
    bucket_key_enabled = false
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.plans.arn
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "plans" {
  bucket     = aws_s3_bucket.plans.id
  depends_on = [aws_s3_bucket_versioning.plans]
  rule {
    id     = "expire-temporary-plans"
    status = "Enabled"
    filter {}
    expiration { days = 1 }
    noncurrent_version_expiration { noncurrent_days = 1 }
    abort_incomplete_multipart_upload { days_after_initiation = 1 }
  }
  rule {
    id     = "remove-expired-markers"
    status = "Enabled"
    filter {}
    expiration { expired_object_delete_marker = true }
  }
}

resource "aws_s3_bucket_notification" "plans" {
  bucket      = aws_s3_bucket.plans.id
  eventbridge = true
}

resource "aws_s3_bucket_logging" "plans" {
  bucket        = aws_s3_bucket.plans.id
  target_bucket = aws_s3_bucket.audit_logs.id
  target_prefix = "terraform-plans/"
  depends_on    = [aws_s3_bucket_policy.audit_logs]
}

resource "aws_s3_bucket_policy" "plans" {
  bucket     = aws_s3_bucket.plans.id
  depends_on = [aws_s3_bucket_public_access_block.plans]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "RequireTLS", Effect = "Deny", Principal = "*", Action = "s3:*",
        Resource  = [local.plan_bucket, "${local.plan_bucket}/*"]
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      },
      {
        Sid       = "RequireSSEKMS", Effect = "Deny", Principal = "*", Action = "s3:PutObject", Resource = "${local.plan_bucket}/*"
        Condition = { StringNotEquals = { "s3:x-amz-server-side-encryption" = "aws:kms" } }
      },
      {
        Sid       = "RequirePlanKey", Effect = "Deny", Principal = "*", Action = "s3:PutObject", Resource = "${local.plan_bucket}/*"
        Condition = { StringNotEquals = { "s3:x-amz-server-side-encryption-aws-kms-key-id" = aws_kms_key.plans.arn } }
      },
      {
        Sid       = "WriteOnce", Effect = "Deny", Principal = "*", Action = "s3:PutObject", Resource = "${local.plan_bucket}/*"
        Condition = { Null = { "s3:if-none-match" = "true" } }
      },
      {
        Sid       = "OnlyPlanningWriter", Effect = "Deny", Principal = "*", Action = "s3:PutObject", Resource = "${local.plan_bucket}/*"
        Condition = { ArnNotEquals = { "aws:PrincipalArn" = aws_iam_role.dev_planning.arn } }
      }
    ]
  })
}

resource "aws_iam_policy" "plan_transfer" {
  for_each = local.transfer
  name     = "nexora-commerce-dev-plan-${each.key}"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = each.value.s3, Resource = local.plan_objects },
      { Effect = "Allow", Action = each.value.kms, Resource = aws_kms_key.plans.arn,
        Condition = {
          StringEquals = { "kms:ViaService" = "s3.us-east-1.amazonaws.com" }
          StringLike   = { "kms:EncryptionContext:aws:s3:arn" = local.plan_objects }
        }
      },
      { Effect = "Deny", NotAction = each.value.s3, Resource = [local.plan_bucket, "${local.plan_bucket}/*"] },
      { Effect = "Deny", NotAction = each.value.kms, Resource = aws_kms_key.plans.arn },
      { Effect = "Deny", Action = ["iam:CreatePolicyVersion", "iam:DeletePolicyVersion", "iam:SetDefaultPolicyVersion", "iam:DeletePolicy"],
      Resource = [for name in keys(local.transfer) : "arn:aws:iam::${local.deployment_account_id}:policy/nexora-commerce-dev-plan-${name}"] }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "plan_transfer" {
  for_each   = local.transfer
  role       = each.value.role
  policy_arn = aws_iam_policy.plan_transfer[each.key].arn
  depends_on = [aws_s3_bucket_policy.plans, aws_s3_bucket_versioning.plans, aws_s3_bucket_server_side_encryption_configuration.plans]
}
