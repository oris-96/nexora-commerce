variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "repository_names" {
  type = set(string)
}

variable "kms_key_arn" {
  type = string
}

variable "image_retention_count" {
  type    = number
  default = 20

  validation {
    condition     = var.image_retention_count >= 5
    error_message = "Retain at least five images."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}