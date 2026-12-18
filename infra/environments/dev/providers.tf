provider "aws" {
  region = var.aws_region

  allowed_account_ids = ["416716458292"]

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}