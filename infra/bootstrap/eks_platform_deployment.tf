locals {
  eks_platform_name = "${var.project_name}-dev-eks"

  eks_platform_arn_prefix = "arn:aws:eks:${var.aws_region}:${data.aws_caller_identity.current.account_id}"

  eks_platform_cluster_arn = "${local.eks_platform_arn_prefix}:cluster/${local.eks_platform_name}"

  eks_platform_resource_arns = [
    local.eks_platform_cluster_arn,
    "${local.eks_platform_arn_prefix}:nodegroup/${local.eks_platform_name}/*/*",
    "${local.eks_platform_arn_prefix}:addon/${local.eks_platform_name}/*/*",
    "${local.eks_platform_arn_prefix}:podidentityassociation/${local.eks_platform_name}/*"
  ]

  eks_platform_key_arn = aws_kms_key.this["dev-eks"].arn

  eks_launch_template_arn = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:launch-template/*"
}

data "aws_iam_policy_document" "eks_platform_deployment" {

  statement {
    sid       = "CreatePrivateDevelopmentCluster"
    actions   = ["eks:CreateCluster"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.aws_region]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Project"
      values   = [var.project_name]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = ["dev"]
    }

    condition {
      test     = "Bool"
      variable = "eks:endpointPublicAccess"
      values   = ["false"]
    }

    condition {
      test     = "Bool"
      variable = "eks:endpointPrivateAccess"
      values   = ["true"]
    }

    condition {
      test     = "Bool"
      variable = "eks:bootstrapClusterCreatorAdminPermissions"
      values   = ["false"]
    }

    condition {
      test     = "StringEquals"
      variable = "eks:authenticationMode"
      values   = ["API"]
    }

    condition {
      test     = "ForAllValues:ArnEquals"
      variable = "eks:encryptionConfigProviderKeyArns"
      values   = [local.eks_platform_key_arn]
    }

    condition {
      test     = "Null"
      variable = "eks:encryptionConfigProviderKeyArns"
      values   = ["false"]
    }
  }

  statement {
    sid = "ManageApprovedCluster"

    actions = [
      "eks:DeleteCluster",
      "eks:UpdateClusterVersion",
      "eks:CreateNodegroup",
      "eks:CreateAddon",
      "eks:CreatePodIdentityAssociation"
    ]

    resources = [
      local.eks_platform_cluster_arn
    ]
  }

  statement {
    sid       = "UpdatePrivateClusterConfiguration"
    actions   = ["eks:UpdateClusterConfig"]
    resources = [local.eks_platform_cluster_arn]

    condition {
      test     = "BoolIfExists"
      variable = "eks:endpointPublicAccess"
      values   = ["false"]
    }

    condition {
      test     = "BoolIfExists"
      variable = "eks:endpointPrivateAccess"
      values   = ["true"]
    }

    condition {
      test     = "StringEqualsIfExists"
      variable = "eks:authenticationMode"
      values   = ["API"]
    }
  }

  statement {
    sid = "ManageApprovedClusterComponents"

    actions = [
      "eks:DeleteNodegroup",
      "eks:UpdateNodegroupConfig",
      "eks:UpdateNodegroupVersion",
      "eks:DeleteAddon",
      "eks:UpdateAddon",
      "eks:DeletePodIdentityAssociation",
      "eks:UpdatePodIdentityAssociation",
      "eks:TagResource",
      "eks:UntagResource"
    ]

    resources = local.eks_platform_resource_arns
  }

  statement {
    sid = "UseApprovedEKSKey"

    actions = [
      "kms:DescribeKey",
      "kms:CreateGrant"
    ]

    resources = [local.eks_platform_key_arn]
  }

  statement {
    sid       = "CreateDevelopmentLaunchTemplate"
    actions   = ["ec2:CreateLaunchTemplate"]
    resources = [local.eks_launch_template_arn]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Project"
      values   = [var.project_name]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = ["dev"]
    }
  }

  statement {
    sid = "ManageDevelopmentLaunchTemplates"

    actions = [
      "ec2:CreateLaunchTemplateVersion",
      "ec2:DeleteLaunchTemplateVersions",
      "ec2:DeleteLaunchTemplate",
      "ec2:ModifyLaunchTemplate"
    ]

    resources = [local.eks_launch_template_arn]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Project"
      values   = [var.project_name]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = ["dev"]
    }
  }

  statement {
    sid    = "AuthorizeApprovedEKSLaunchResources"
    effect = "Allow"

    actions = ["ec2:RunInstances"]

    resources = [
      "arn:aws:ec2:us-east-1::image/ami-*",
      "arn:aws:ec2:us-east-1:416716458292:network-interface/*",
      "arn:aws:ec2:us-east-1:416716458292:launch-template/lt-03a09c316ca6d23c0",
      "arn:aws:ec2:us-east-1:416716458292:subnet/subnet-077248e2c16a71e60",
      "arn:aws:ec2:us-east-1:416716458292:subnet/subnet-040c3e59da469d97a",
      "arn:aws:ec2:us-east-1:416716458292:security-group/sg-0200334dab3d1074d",
      "arn:aws:ec2:us-east-1:416716458292:security-group/sg-0c6f01d97dd596a52"
    ]

    condition {
      test     = "ArnEquals"
      variable = "ec2:LaunchTemplate"

      values = [
        "arn:aws:ec2:us-east-1:416716458292:launch-template/lt-03a09c316ca6d23c0"
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = ["us-east-1"]
    }
  }

  statement {
    sid    = "AuthorizeApprovedEKSInstanceType"
    effect = "Allow"

    actions = ["ec2:RunInstances"]

    resources = [
      "arn:aws:ec2:us-east-1:416716458292:instance/*"
    ]

    condition {
      test     = "ArnEquals"
      variable = "ec2:LaunchTemplate"

      values = [
        "arn:aws:ec2:us-east-1:416716458292:launch-template/lt-03a09c316ca6d23c0"
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "ec2:InstanceType"
      values   = ["t3.medium"]
    }

    condition {
      test     = "StringEquals"
      variable = "ec2:MetadataHttpTokens"
      values   = ["required"]
    }
  }

  statement {
    sid    = "AuthorizeEncryptedEKSVolumes"
    effect = "Allow"

    actions = ["ec2:RunInstances"]

    resources = [
      "arn:aws:ec2:us-east-1:416716458292:volume/*"
    ]

    condition {
      test     = "ArnEquals"
      variable = "ec2:LaunchTemplate"

      values = [
        "arn:aws:ec2:us-east-1:416716458292:launch-template/lt-03a09c316ca6d23c0"
      ]
    }

    condition {
      test     = "Bool"
      variable = "ec2:Encrypted"
      values   = ["true"]
    }

    condition {
      test     = "StringEquals"
      variable = "ec2:VolumeType"
      values   = ["gp3"]
    }
  }
}

resource "aws_iam_policy" "eks_platform_deployment" {
  name        = "${var.project_name}-dev-eks-platform-deployment"
  description = "Controlled deployment of the private development EKS platform"
  policy      = data.aws_iam_policy_document.eks_platform_deployment.json
}

resource "aws_iam_role_policy_attachment" "eks_platform_deployment" {
  role       = aws_iam_role.terraform_dev_deployment.name
  policy_arn = aws_iam_policy.eks_platform_deployment.arn
}

data "aws_iam_policy_document" "eks_platform_read" {

  statement {
    sid = "ReadApprovedEKSPlatform"

    actions = [
      "eks:DescribeCluster",
      "eks:DescribeNodegroup",
      "eks:DescribeAddon",
      "eks:DescribeUpdate",
      "eks:DescribePodIdentityAssociation",
      "eks:ListNodegroups",
      "eks:ListAddons",
      "eks:ListPodIdentityAssociations",
      "eks:ListTagsForResource"
    ]

    resources = local.eks_platform_resource_arns
  }

  statement {
    sid = "DiscoverSupportedEKSConfigurations"

    actions = [
      "eks:DescribeAddonVersions",
      "eks:DescribeAddonConfiguration",
      "eks:DescribeClusterVersions"
    ]

    resources = ["*"]
  }

  statement {
    sid = "ReadApprovedEKSIdentities"

    actions = [
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListRoleTags"
    ]

    resources = [
      for component in ["cluster", "node", "cni"] :
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${local.eks_platform_name}-${component}-role"
    ]
  }

  statement {
    sid       = "DescribeEKSKey"
    actions   = ["kms:DescribeKey"]
    resources = [local.eks_platform_key_arn]
  }
}

resource "aws_iam_policy" "eks_platform_read" {
  name   = "${var.project_name}-dev-eks-platform-read"
  policy = data.aws_iam_policy_document.eks_platform_read.json
}

resource "aws_iam_role_policy_attachment" "eks_platform_read_planning" {
  role       = aws_iam_role.dev_planning.name
  policy_arn = aws_iam_policy.eks_platform_read.arn
}

resource "aws_iam_role_policy_attachment" "eks_platform_read_deployment" {
  role       = aws_iam_role.terraform_dev_deployment.name
  policy_arn = aws_iam_policy.eks_platform_read.arn
}