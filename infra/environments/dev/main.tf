module "vpc" {
  source = "../../modules/vpc"

  project_name = var.project_name
  environment  = var.environment
  vpc_cidr     = "10.10.0.0/16"
  subnets = {
    private-a = {
      cidr_block        = "10.10.0.0/18"
      availability_zone = "us-east-1a"
      tier              = "private"
    },
    private-b = {
      cidr_block        = "10.10.64.0/18"
      availability_zone = "us-east-1b"
      tier              = "private"
    },
    public-a = {
      cidr_block        = "10.10.128.0/22"
      availability_zone = "us-east-1a"
      tier              = "public"
    },
    public-b = {
      cidr_block        = "10.10.132.0/22"
      availability_zone = "us-east-1b"
      tier              = "public"
    },
    isolated-a = {
      cidr_block        = "10.10.136.0/24"
      availability_zone = "us-east-1a"
      tier              = "isolated"
    },
    isolated-b = {
      cidr_block        = "10.10.137.0/24"
      availability_zone = "us-east-1b"
      tier              = "isolated"
    }
  }

  nat_gateway_mode       = "none"
  nat_gateway_subnet_key = "public-a"

  s3_endpoint_policy = data.aws_iam_policy_document.s3_endpoint.json

  tags = {
    Component = "Networking"
  }
}