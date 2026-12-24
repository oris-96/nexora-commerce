variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "permissions_boundary_arns" {
  description = "Approved permissions boundaries for EKS identities"

  type = object({
    cluster = string
    node    = string
    cni     = string
  })
}

variable "tags" {
  type    = map(string)
  default = {}
}