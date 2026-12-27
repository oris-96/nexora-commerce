variable "enable_sigstore_admission" {
  description = "Provision deferred Sigstore prerequisites only after separate approval. Keep enabled once provisioned."
  type        = bool
  default     = false
  nullable    = false
}

variable "enable_platform_mirror_trust" {
  type        = bool
  default     = false
  description = "Enable only after platform-mirror-dev has protected main and mandatory owner approval."
}

locals {
  verifier_name       = "${var.project_name}-dev-sigstore-reader"
  verifier_arn        = "arn:aws:iam::${local.deployment_account_id}:role/${local.verifier_name}"
  admission_ecr       = "arn:aws:ecr:${var.aws_region}:${local.deployment_account_id}:repository/${var.project_name}"
  mirror_repositories = [for image in ["policy-controller", "kubectl"] : "${local.admission_ecr}/admission/${image}"]
  admission_roles = {
    verifier = {
      name         = local.verifier_name
      repositories = ["${local.admission_ecr}/security-validation"]
      actions      = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"]
      trust = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect    = "Allow"
          Principal = { Service = "pods.eks.amazonaws.com" }
          Action    = ["sts:AssumeRole", "sts:TagSession"]
          Condition = {
            StringEquals = {
              "aws:RequestTag/eks-cluster-arn"            = local.eks_platform_cluster_arn
              "aws:RequestTag/kubernetes-namespace"       = "cosign-system"
              "aws:RequestTag/kubernetes-service-account" = "sigstore-verifier"
            }
          }
        }]
      })
    }
    mirror = {
      name         = "${var.project_name}-dev-platform-mirror"
      repositories = local.mirror_repositories
      actions = [
        "ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"
      ]
      trust = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect    = var.enable_platform_mirror_trust ? "Allow" : "Deny"
          Principal = { Federated = "arn:aws:iam::${local.deployment_account_id}:oidc-provider/token.actions.githubusercontent.com" }
          Action    = "sts:AssumeRoleWithWebIdentity"
          Condition = {
            StringEquals = {
              "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
              "token.actions.githubusercontent.com:sub" = "repo:oris-96@55307629/nexora-commerce@1498451175:environment:platform-mirror-dev"
            }
          }
        }]
      })
    }
  }
}

# The bootstrap-owned allowlist is both the role grant and its maximum permissions.
resource "aws_iam_policy" "admission" {
  for_each = { for name, role in local.admission_roles : name => role if var.enable_sigstore_admission }
  name     = each.value.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow", Action = "ecr:GetAuthorizationToken", Resource = "*"
        Condition = { StringEquals = { "aws:RequestedRegion" = var.aws_region } }
      },
      { Effect = "Allow", Action = each.value.actions, Resource = each.value.repositories }
    ]
  })
}

resource "aws_iam_role" "admission" {
  for_each             = { for name, role in local.admission_roles : name => role if var.enable_sigstore_admission }
  name                 = each.value.name
  assume_role_policy   = each.value.trust
  permissions_boundary = aws_iam_policy.admission[each.key].arn
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "admission" {
  for_each   = { for name, role in local.admission_roles : name => role if var.enable_sigstore_admission }
  role       = aws_iam_role.admission[each.key].name
  policy_arn = aws_iam_policy.admission[each.key].arn
}
