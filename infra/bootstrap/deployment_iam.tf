data "aws_iam_policy_document" "dev_iam_deployment" {
  statement {
    sid    = "CreateApprovedBoundedRole"
    effect = "Allow"

    actions = [
      "iam:CreateRole"
    ]

    resources = [
      local.dev_flow_logs_role_arn
    ]

    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"

      values = [
        aws_iam_policy.dev_flow_logs_boundary.arn
      ]
    }
  }

  statement {
    sid    = "ManageApprovedFlowLogsRole"
    effect = "Allow"

    actions = [
      "iam:GetRole",
      "iam:DeleteRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:UpdateRole",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:ListRoleTags",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:PutRolePolicy",
      "iam:GetRolePolicy",
      "iam:DeleteRolePolicy"
    ]

    resources = [
      local.dev_flow_logs_role_arn
    ]
  }

  statement {
    sid    = "ManageApprovedReconciliationPolicy"
    effect = "Allow"

    actions = [
      "iam:CreatePolicy",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListPolicyVersions",
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
      "iam:DeletePolicy",
      "iam:ListEntitiesForPolicy",
      "iam:TagPolicy",
      "iam:UntagPolicy",
      "iam:ListPolicyTags"
    ]

    resources = [
      local.dev_reconciliation_policy_arn
    ]
  }

  statement {
    sid    = "PassApprovedRoleToFlowLogs"
    effect = "Allow"

    actions = [
      "iam:PassRole"
    ]

    resources = [
      local.dev_flow_logs_role_arn
    ]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"

      values = [
        "vpc-flow-logs.amazonaws.com"
      ]
    }
  }

  statement {
    sid    = "ProtectPermissionsBoundary"
    effect = "Deny"

    actions = [
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
      "iam:DeletePolicy"
    ]

    resources = [
      aws_iam_policy.dev_flow_logs_boundary.arn
    ]
  }

  statement {
    sid    = "PreventBoundaryRemovalOrReplacement"
    effect = "Deny"

    actions = [
      "iam:DeleteRolePermissionsBoundary",
      "iam:PutRolePermissionsBoundary"
    ]

    resources = ["*"]
  }


}

resource "aws_iam_policy" "dev_iam_deployment" {
  name        = "nexora-commerce-dev-iam-deployment"
  description = "Controlled IAM delegation for development infrastructure"

  policy = data.aws_iam_policy_document.dev_iam_deployment.json

  tags = {
    Project     = "nexora-commerce"
    Environment = "dev"
    Component   = "IAMGovernance"
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy_attachment" "dev_iam_deployment" {
  role       = "nexora-commerce-terraform-dev-deployment-role"
  policy_arn = aws_iam_policy.dev_iam_deployment.arn
}