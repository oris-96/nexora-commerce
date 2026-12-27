variable "enable_sigstore_admission" {
  description = "Provision deferred Sigstore prerequisites only after separate approval. Keep enabled once provisioned."
  type        = bool
  default     = false
  nullable    = false
}

variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "cluster_version" {
  type = string
}

variable "private_subnet_ids" {
  type = set(string)

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "At least two cluster subnets are required."
  }
}

variable "cluster_role_arn" {
  type = string
}

variable "node_role_arn" {
  type = string
}

variable "vpc_cni_role_arn" {
  type = string
}

variable "endpoint_client_security_group_id" {
  type = string
}

variable "s3_prefix_list_id" {
  type = string
}

variable "kms_key_arn" {
  description = "Customer-managed key for Kubernetes secret encryption"
  type        = string
}

variable "instance_types" {
  type    = list(string)
  default = ["t3.medium"]
}

variable "node_scaling" {
  type = object({
    min     = number
    desired = number
    max     = number
  })

  default = {
    min     = 1
    desired = 2
    max     = 3
  }

  validation {
    condition = (
      var.node_scaling.min >= 0 &&
      var.node_scaling.min <= var.node_scaling.desired &&
      var.node_scaling.desired <= var.node_scaling.max
    )

    error_message = "Invalid node scaling configuration."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "addon_versions" {
  description = "Approved EKS managed add-on versions"

  type = object({
    vpc_cni            = string
    kube_proxy         = string
    coredns            = string
    pod_identity_agent = string
  })
}

variable "access_entries" {
  description = "Explicitly approved Kubernetes access identities"

  type = map(object({
    principal_arn = string
    policy_arn    = string
  }))

  default = {}
}

variable "vpc_id" {
  description = "VPC hosting the EKS cluster"
  type        = string
}
