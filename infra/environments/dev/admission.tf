variable "enable_sigstore_admission" {
  description = "Provision deferred Sigstore prerequisites only after separate approval. Keep enabled once provisioned."
  type        = bool
  default     = false
  nullable    = false
}

locals {
  verifier_name      = "${var.project_name}-${var.environment}-sigstore-reader"
  verifier_arn       = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${local.verifier_name}"
  verifier_actions   = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"]
  fixture_arn        = module.ecr.repository_arns["security-validation"]
  verifier_sa        = "sigstore-verifier"
  verifier_namespace = "cosign-system"
}

resource "aws_eks_pod_identity_association" "verifier" {
  count           = var.enable_eks && var.enable_sigstore_admission ? 1 : 0
  cluster_name    = module.eks[0].cluster_name
  namespace       = local.verifier_namespace
  service_account = local.verifier_sa
  role_arn        = local.verifier_arn
}
