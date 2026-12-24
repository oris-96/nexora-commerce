locals {
  eks_interface_endpoints = {
    ecr-api = {
      service_name = "com.amazonaws.${var.aws_region}.ecr.api"
      policy       = data.aws_iam_policy_document.ecr_endpoint.json
    }

    ecr-dkr = {
      service_name = "com.amazonaws.${var.aws_region}.ecr.dkr"
      policy       = data.aws_iam_policy_document.ecr_endpoint.json
    }

    ec2 = {
      service_name = "com.amazonaws.${var.aws_region}.ec2"
      policy       = data.aws_iam_policy_document.ec2_endpoint.json
    }

    eks-auth = {
      service_name = "com.amazonaws.${var.aws_region}.eks-auth"
      policy       = data.aws_iam_policy_document.eks_auth_endpoint.json
    }
  }
}

module "eks_endpoints" {
  count = var.enable_eks_endpoints ? 1 : 0

  source = "../../modules/vpc-endpoints"

  project_name = var.project_name
  environment  = var.environment
  vpc_id       = module.vpc.vpc_id
  subnet_ids   = module.vpc.private_subnet_ids

  endpoints = local.eks_interface_endpoints

  tags = {
    Purpose = "PrivateEKSConnectivity"
  }
}

output "eks_interface_endpoint_ids" {
  description = "Private EKS connectivity endpoints"

  value = var.enable_eks_endpoints ? (
    module.eks_endpoints[0].endpoint_ids
  ) : {}
}

output "eks_endpoint_client_security_group_id" {
  description = "Security group for EKS endpoint clients"

  value = var.enable_eks_endpoints ? (
    module.eks_endpoints[0].client_security_group_id
  ) : null
}