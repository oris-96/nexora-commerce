output "state_bucket_name" {
  value = aws_s3_bucket.terraform_state_bucket.id
}

output "state_bucket_arn" {
  value = aws_s3_bucket.terraform_state_bucket.arn
}

output "aws_region" {
  value = aws_s3_bucket.terraform_state_bucket.region
}

output "kms_key_arns" {
  description = "Bootstrap-managed encryption key ARNs"

  value = {
    for name, key in aws_kms_key.this :
    name => key.arn
  }
}

output "audit_bucket_name" {
  value = aws_s3_bucket.audit_logs.id
}