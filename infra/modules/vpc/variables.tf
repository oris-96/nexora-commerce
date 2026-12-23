variable "project_name" {
  type = string
}

variable "environment" {
  type        = string
  description = "the current environment to deploy resources"
}

variable "vpc_cidr" {
  type        = string
  description = "cidr range for our vpc"

  validation {
    condition = (
      can(cidrnetmask(var.vpc_cidr)) &&
      can(regex("/(1[6-9]|2[0-8])$", var.vpc_cidr))
    )

    error_message = "The VPC CIDR must be a valid IPv4 CIDR block between /16 and /28."
  }

}

variable "enable_dns_support" {
  type        = bool
  description = "Enable DNS resolution within the VPC"
  default     = true
}

variable "enable_dns_hostnames" {
  type        = bool
  description = "Enable DNS hostnames within the VPC"
  default     = true
}

variable "tags" {
  type        = map(string)
  description = "Additional resource tags"
  default     = {}
}

variable "subnets" {
  description = "subnet configuration"
  type = map(object({
    cidr_block        = string
    availability_zone = string
    tier              = string
  }))
  validation {
    condition = alltrue([
      for subnet in values(var.subnets) :
      contains(["public", "private", "isolated"], subnet.tier)
    ])

    error_message = "Subnet tier must be public, private, or isolated."
  }

}

variable "nat_gateway_mode" {
  description = "NAT Gateway deployment mode"
  type        = string
  default     = "none"
  nullable    = false

  validation {
    condition = contains(
      ["none", "single", "per_az"],
      var.nat_gateway_mode
    )

    error_message = "NAT Gateway mode must be none, single, or per_az."
  }
}

variable "nat_gateway_subnet_key" {
  description = "Public subnet key for the single NAT Gateway"
  type        = string
  default     = null

  validation {
    condition = (
      var.nat_gateway_mode != "single" ||
      try(var.subnets[var.nat_gateway_subnet_key].tier == "public", false)
    )
    error_message = "When nat_gateway_mode is 'single', nat_gateway_subnet_key must reference an existing subnet with tier = 'public'."
  }
}

variable "s3_endpoint_policy" {
  description = "IAM policy JSON governing access through the S3 endpoint"
  type        = string
}