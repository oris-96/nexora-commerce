terraform {
  backend "s3" {
    bucket       = "nexora-commerce-tfstate-416716458292-us-east-1"
    key          = "bootstrap/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}