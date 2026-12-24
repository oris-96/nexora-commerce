variable "enable_admin_access" {
  description = "Enable private EKS administrative access"
  type        = bool
  default     = false
}

locals {
  admin_access_prefix = "${var.project_name}-dev"
  admin_eks_name      = "${local.admin_access_prefix}-eks"
  admin_host_name     = "${local.admin_access_prefix}-access-host"

  admin_principal_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_adaccess_ace6bab51636e8a9"

  admin_ssm_service_actions = {
    ssm = [
      "ssm:UpdateInstanceInformation"
    ]

    ssmmessages = [
      "ssmmessages:CreateControlChannel",
      "ssmmessages:CreateDataChannel",
      "ssmmessages:OpenControlChannel",
      "ssmmessages:OpenDataChannel"
    ]
  }

  admin_access_tags = {
    Project     = var.project_name
    Environment = "dev"
    ManagedBy   = "Terraform"
    Component   = "AdministrativeAccess"
  }
}

data "aws_eks_cluster" "admin_access" {
  count = var.enable_admin_access ? 1 : 0
  name  = local.admin_eks_name

  lifecycle {
    postcondition {
      condition = (
        self.vpc_config[0].endpoint_private_access &&
        !self.vpc_config[0].endpoint_public_access
      )

      error_message = "Administrative access requires a private-only EKS cluster."
    }
  }
}

data "aws_subnet" "admin_access" {
  count = var.enable_admin_access ? 1 : 0

  vpc_id = data.aws_eks_cluster.admin_access[0].vpc_config[0].vpc_id

  filter {
    name   = "tag:Name"
    values = ["${local.admin_access_prefix}-private-a"]
  }
}

data "aws_ssm_parameter" "admin_access_ami" {
  count = var.enable_admin_access ? 1 : 0

  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_vpc_endpoint_service" "admin_access" {
  for_each = {
    for name, actions in local.admin_ssm_service_actions :
    name => actions if var.enable_admin_access
  }

  service_name = "com.amazonaws.${var.aws_region}.${each.key}"
  service_type = "Interface"
}

data "aws_iam_policy_document" "admin_access_host_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "admin_access_host" {
  count = var.enable_admin_access ? 1 : 0

  name               = "${local.admin_host_name}-role"
  assume_role_policy = data.aws_iam_policy_document.admin_access_host_trust.json

  tags = local.admin_access_tags
}

data "aws_iam_policy_document" "admin_access_host" {
  statement {
    sid    = "AllowSessionManagerConnectivity"
    effect = "Allow"

    actions = flatten(
      values(local.admin_ssm_service_actions)
    )

    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "admin_access_host" {
  count = var.enable_admin_access ? 1 : 0

  name   = "session-manager-connectivity"
  role   = aws_iam_role.admin_access_host[0].name
  policy = data.aws_iam_policy_document.admin_access_host.json
}

resource "aws_iam_instance_profile" "admin_access_host" {
  count = var.enable_admin_access ? 1 : 0

  name = local.admin_host_name
  role = aws_iam_role.admin_access_host[0].name

  tags = local.admin_access_tags
}

resource "aws_vpc_security_group_egress_rule" "admin_to_eks" {
  count = var.enable_admin_access ? 1 : 0

  security_group_id = (
    module.admin_ssm_endpoints[0].client_security_group_id
  )

  referenced_security_group_id = (
    data.aws_eks_cluster.admin_access[0].vpc_config[0].cluster_security_group_id
  )

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "Administrative HTTPS access to EKS"
}

resource "aws_vpc_security_group_ingress_rule" "eks_from_admin" {
  count = var.enable_admin_access ? 1 : 0

  security_group_id = (
    data.aws_eks_cluster.admin_access[0].vpc_config[0].cluster_security_group_id
  )

  referenced_security_group_id = (
    module.admin_ssm_endpoints[0].client_security_group_id
  )

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "EKS API access from approved administrative host"
}

resource "aws_instance" "admin_access_host" {
  count = var.enable_admin_access ? 1 : 0

  ami           = nonsensitive(data.aws_ssm_parameter.admin_access_ami[0].value)
  instance_type = "t3.micro"

  subnet_id                   = data.aws_subnet.admin_access[0].id
  associate_public_ip_address = false

  vpc_security_group_ids = [
    module.admin_ssm_endpoints[0].client_security_group_id
  ]

  iam_instance_profile = aws_iam_instance_profile.admin_access_host[0].name

  ebs_optimized = true

  credit_specification {
    cpu_credits = "standard"
  }

  root_block_device {
    encrypted             = true
    volume_type           = "gp3"
    volume_size           = 8
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "disabled"
  }

  tags = merge(local.admin_access_tags, {
    Name = local.admin_host_name
  })

  depends_on = [
    aws_iam_role_policy.admin_access_host,
    module.admin_ssm_endpoints,
    aws_vpc_security_group_egress_rule.admin_to_eks,
    aws_vpc_security_group_ingress_rule.eks_from_admin
  ]
}

resource "aws_eks_access_entry" "admin" {
  count = var.enable_admin_access ? 1 : 0

  cluster_name  = data.aws_eks_cluster.admin_access[0].name
  principal_arn = local.admin_principal_arn

  type = "STANDARD"

  tags = local.admin_access_tags
}

resource "aws_eks_access_policy_association" "admin" {
  count = var.enable_admin_access ? 1 : 0

  cluster_name  = aws_eks_access_entry.admin[0].cluster_name
  principal_arn = aws_eks_access_entry.admin[0].principal_arn

  policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}

output "admin_access_instance_id" {
  description = "Private administrative access instance ID"
  value       = try(aws_instance.admin_access_host[0].id, null)
}

module "admin_ssm_endpoints" {
  count = var.enable_admin_access ? 1 : 0

  source = "../modules/vpc-endpoints"

  project_name = var.project_name
  environment  = "dev"
  name_suffix  = "admin"

  vpc_id = data.aws_eks_cluster.admin_access[0].vpc_config[0].vpc_id

  subnet_ids = [
    data.aws_subnet.admin_access[0].id
  ]

  endpoints = {
    for service, actions in local.admin_ssm_service_actions :

    service => {
      service_name = data.aws_vpc_endpoint_service.admin_access[service].service_name

      policy = data.aws_vpc_endpoint_service.admin_access[service].vpc_endpoint_policy_supported ? jsonencode({
        Version = "2012-10-17"

        Statement = [{
          Effect    = "Allow"
          Principal = "*"
          Action    = actions
          Resource  = "*"

          Condition = {
            ArnEquals = {
              "aws:PrincipalArn" = aws_iam_role.admin_access_host[0].arn
            }
          }
        }]
      }) : null
    }
  }

  tags = {
    Purpose = "PrivateAdministrativeConnectivity"
  }
}