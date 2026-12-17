output "state_bucket_name" {
  value = aws_s3_bucket.terraform_state_bucket.id
}

output "state_bucket_arn" {
  value = aws_s3_bucket.terraform_state_bucket.arn
}

output "aws_region" {
  value = aws_s3_bucket.terraform_state_bucket.region
}