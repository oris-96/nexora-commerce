variable "aws_region" {
  description = "AWS deployment region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "nexora-commerce"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "enable_eks_endpoints" {
  description = "Enable billable private EKS connectivity"
  type        = bool
  default     = true
}

variable "eks_addon_versions" {
  description = "Approved managed add-on versions"

  type = object({
    vpc_cni            = string
    kube_proxy         = string
    coredns            = string
    pod_identity_agent = string
  })

  default = {
    vpc_cni            = "v1.23.3-eksbuild.2"
    kube_proxy         = "v1.36.0-eksbuild.71"
    coredns            = "v1.14.7-eksbuild.42"
    pod_identity_agent = "v1.4.1-eksbuild.3"
  }
}

variable "enable_eks" {
  description = "Enable the EKS platform"
  type        = bool
  default     = true

  validation {
    condition     = !var.enable_eks || var.enable_eks_endpoints
    error_message = "Private interface endpoints must be enabled when EKS is enabled."
  }
}

variable "eks_cluster_version" {
  description = "Kubernetes version for EKS"
  type        = string
  default     = "1.36"
}

variable "ecr_kms_key_arn" {
  description = "Customer-managed KMS key for ECR"
  type        = string
}