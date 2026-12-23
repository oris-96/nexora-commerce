terraform {
  backend "s3" {
    bucket       = "nexora-commerce-tfstate-416716458292-us-east-1"
    key          = "bootstrap/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
    kms_key_id   = "arn:aws:kms:us-east-1:416716458292:key/f058f3c8-cf4d-41dd-baa7-12301fe01ab6"
  }
}