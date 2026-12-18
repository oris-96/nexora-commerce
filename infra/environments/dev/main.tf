resource "terraform_data" "backend_validation" {
  input = {
    project     = var.project_name
    environment = var.environment
    purpose     = "Remote backend validation"
    managed_by  = "Terraform"
  }
}