variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "vpc_id" {
  description = "VPC hosting the interface endpoints"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets hosting endpoint network interfaces"
  type        = set(string)

  validation {
    condition     = length(var.subnet_ids) >= 1
    error_message = "At least one endpoint subnet is required."
  }
}

variable "endpoints" {
  description = "Interface endpoint services and their policies"

  type = map(object({
    service_name        = string
    policy              = optional(string)
    private_dns_enabled = optional(bool, true)
  }))

  validation {
    condition = alltrue([
      for endpoint in values(var.endpoints) :
      endpoint.policy == null ? true : can(jsondecode(endpoint.policy))
    ])

    error_message = "Endpoint policies must contain valid JSON."
  }
}

variable "tags" {
  description = "Additional resource tags"
  type        = map(string)
  default     = {}
}

variable "name_suffix" {
  description = "Optional suffix for separating endpoint infrastructure"
  type        = string
  default     = ""
}