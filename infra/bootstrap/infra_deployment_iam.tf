locals {
  dev_deployment_region = "us-east-1"

  dev_reconciliation_bucket_name = "nexora-commerce-dev-reconciliation-reports-${local.deployment_account_id}"

  dev_reconciliation_bucket_arn = "arn:aws:s3:::${local.dev_reconciliation_bucket_name}"

  dev_deployment_role_arn = "arn:aws:iam::${local.deployment_account_id}:role/nexora-commerce-terraform-dev-deployment-role"
}

data "aws_iam_policy_document" "dev_infrastructure_deployment" {
  statement {
    sid    = "ReadNetworkInfrastructure"
    effect = "Allow"

    actions = [
      "ec2:Describe*"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.dev_deployment_region]
    }
  }

  statement {
    sid    = "ManageNetworkInfrastructure"
    effect = "Allow"

    actions = [
      # VPC
      "ec2:CreateVpc",
      "ec2:DeleteVpc",
      "ec2:ModifyVpcAttribute",

      # Subnets
      "ec2:CreateSubnet",
      "ec2:DeleteSubnet",
      "ec2:ModifySubnetAttribute",

      # Internet gateways
      "ec2:CreateInternetGateway",
      "ec2:AttachInternetGateway",
      "ec2:DetachInternetGateway",
      "ec2:DeleteInternetGateway",

      # Route tables and routes
      "ec2:CreateRouteTable",
      "ec2:DeleteRouteTable",
      "ec2:CreateRoute",
      "ec2:ReplaceRoute",
      "ec2:DeleteRoute",
      "ec2:AssociateRouteTable",
      "ec2:DisassociateRouteTable",
      "ec2:ReplaceRouteTableAssociation",

      # NAT gateways and Elastic IPs
      "ec2:AllocateAddress",
      "ec2:ReleaseAddress",
      "ec2:CreateNatGateway",
      "ec2:DeleteNatGateway",

      # VPC endpoints
      "ec2:CreateVpcEndpoint",
      "ec2:ModifyVpcEndpoint",
      "ec2:DeleteVpcEndpoints",

      # Security groups
      "ec2:CreateSecurityGroup",
      "ec2:DeleteSecurityGroup",
      "ec2:AuthorizeSecurityGroupIngress",
      "ec2:AuthorizeSecurityGroupEgress",
      "ec2:RevokeSecurityGroupIngress",
      "ec2:RevokeSecurityGroupEgress",
      "ec2:ModifySecurityGroupRules",
      "ec2:UpdateSecurityGroupRuleDescriptionsIngress",
      "ec2:UpdateSecurityGroupRuleDescriptionsEgress",

      # VPC Flow Logs
      "ec2:CreateFlowLogs",
      "ec2:DeleteFlowLogs",

      # Resource tagging
      "ec2:CreateTags",
      "ec2:DeleteTags"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.dev_deployment_region]
    }
  }

  statement {
    sid    = "ManageApprovedReconciliationBucket"
    effect = "Allow"

    actions = [
      "s3:CreateBucket",
      "s3:DeleteBucket",
      "s3:ListBucket",
      "s3:GetBucketLocation",

      # Bucket configuration
      "s3:GetBucketAcl",
      "s3:GetBucketPolicy",
      "s3:PutBucketPolicy",
      "s3:DeleteBucketPolicy",
      "s3:GetBucketPolicyStatus",

      # Public access protection
      "s3:GetBucketPublicAccessBlock",
      "s3:PutBucketPublicAccessBlock",

      # Object ownership
      "s3:GetBucketOwnershipControls",
      "s3:PutBucketOwnershipControls",

      # Versioning
      "s3:GetBucketVersioning",
      "s3:PutBucketVersioning",

      # Encryption
      "s3:GetEncryptionConfiguration",
      "s3:PutEncryptionConfiguration",

      # Terraform refresh operations
      "s3:GetBucketCORS",
      "s3:GetBucketWebsite",
      "s3:GetBucketLogging",
      "s3:GetBucketNotification",
      "s3:GetBucketRequestPayment",
      "s3:GetBucketObjectLockConfiguration",
      "s3:GetBucketTagging",
      "s3:GetLifecycleConfiguration",
      "s3:GetReplicationConfiguration",
      "s3:GetAccelerateConfiguration",

      # Resource tagging
      "s3:PutBucketTagging",

      "s3:PutLifecycleConfiguration",
      "s3:PutBucketNotification",
      "s3:PutBucketLogging",
    ]

    resources = [
      local.dev_reconciliation_bucket_arn
    ]
  }

  statement {
    sid    = "ManageApprovedFlowLogsGroup"
    effect = "Allow"

    actions = [
      "logs:CreateLogGroup",
      "logs:DeleteLogGroup",
      "logs:PutRetentionPolicy",
      "logs:DeleteRetentionPolicy",
      "logs:ListTagsLogGroup",
      "logs:TagLogGroup",
      "logs:UntagLogGroup",
      "logs:ListTagsForResource",
      "logs:TagResource",
      "logs:UntagResource"
    ]

    resources = [
      local.dev_flow_logs_group_arn,
      "${local.dev_flow_logs_group_arn}:*"
    ]
  }

  statement {
    sid    = "DiscoverCloudWatchLogGroups"
    effect = "Allow"

    actions = [
      "logs:DescribeLogGroups"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.dev_deployment_region]
    }
  }

  statement {
    sid    = "ProtectDeploymentIdentity"
    effect = "Deny"

    actions = [
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy",
      "iam:PutRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:UpdateAssumeRolePolicy",
      "iam:UpdateRole",
      "iam:DeleteRole",
      "iam:PutRolePermissionsBoundary",
      "iam:DeleteRolePermissionsBoundary"
    ]

    resources = [
      local.dev_deployment_role_arn,
      aws_iam_role.dev_ecr_publishing.arn,
      aws_iam_role.dev_planning.arn
    ]
  }

  statement {
    sid    = "ProtectDeploymentPolicies"
    effect = "Deny"

    actions = [
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
      "iam:DeletePolicy"
    ]

    resources = [
      "arn:aws:iam::${local.deployment_account_id}:policy/nexora-commerce-terraform-dev-state-access",
      "arn:aws:iam::${local.deployment_account_id}:policy/nexora-commerce-dev-iam-deployment",
      "arn:aws:iam::${local.deployment_account_id}:policy/nexora-commerce-dev-infrastructure-deployment",
      "arn:aws:iam::${local.deployment_account_id}:policy/nexora-commerce-dev-eks-identity-deployment",
      "arn:aws:iam::${local.deployment_account_id}:policy/nexora-commerce-dev-eks-platform-deployment",
      "arn:aws:iam::${local.deployment_account_id}:policy/nexora-commerce-dev-eks-platform-read",
      "arn:aws:iam::${local.deployment_account_id}:policy/${var.project_name}-dev-ecr-deployment",
      aws_iam_policy.dev_ecr_publishing.arn
    ]
  }

  statement {
    sid    = "UseTerraformStateEncryptionKey"
    effect = "Allow"

    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey"
    ]

    resources = [
      aws_kms_key.this["terraform-state"].arn
    ]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"

      values = [
        "s3.${local.dev_deployment_region}.amazonaws.com"
      ]
    }

    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"

      values = [
        "${aws_s3_bucket.terraform_state_bucket.arn}/dev/terraform.tfstate",
        "${aws_s3_bucket.terraform_state_bucket.arn}/dev/terraform.tfstate.tflock"
      ]
    }
  }

  statement {
    sid    = "DescribeApprovedEncryptionKeys"
    effect = "Allow"

    actions = [
      "kms:DescribeKey"
    ]

    resources = [
      aws_kms_key.this["terraform-state"].arn,
      aws_kms_key.this["dev-reconciliation"].arn,
      aws_kms_key.this["dev-flow-logs"].arn
    ]
  }


}

resource "aws_iam_policy" "dev_infrastructure_deployment" {
  name        = "nexora-commerce-dev-infrastructure-deployment"
  description = "Scoped infrastructure lifecycle permissions for development"

  policy = data.aws_iam_policy_document.dev_infrastructure_deployment.json

  tags = {
    Project     = "nexora-commerce"
    Environment = "dev"
    Component   = "IAMGovernance"
    Purpose     = "InfrastructureDeployment"
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy_attachment" "dev_infrastructure_deployment" {
  role       = "nexora-commerce-terraform-dev-deployment-role"
  policy_arn = aws_iam_policy.dev_infrastructure_deployment.arn
}