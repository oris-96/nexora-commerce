module "ecr" {
  source = "../../modules/ecr"

  project_name = var.project_name
  environment  = var.environment

  repository_names = concat([
    "payment-service",
    "order-service",
    "reconciliation-worker",
    "security-validation"
  ], var.enable_sigstore_admission ? ["admission/policy-controller", "admission/kubectl"] : [])

  kms_key_arn = var.ecr_kms_key_arn

  image_retention_count = 20

  tags = {
    Purpose            = "ApplicationArtifacts"
    DataClassification = "Internal"
  }
}

output "ecr_repository_urls" {
  value = module.ecr.repository_urls
}

output "ecr_repository_arns" {
  value = module.ecr.repository_arns
}