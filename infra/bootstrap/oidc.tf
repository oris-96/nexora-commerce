resource "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"

  client_id_list = [
    "sts.amazonaws.com"
  ]

  thumbprint_list = [
    "ab9d0263244dd0326eb67015705a667e79cfe998"
  ]

  lifecycle {
    prevent_destroy = true
  }
}

data "aws_iam_policy_document" "github_dev_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:oris-96@55307629/nexora-commerce@1498451175:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "terraform_dev_deployment" {
  name               = "${var.project_name}-terraform-dev-deployment-role"
  assume_role_policy = data.aws_iam_policy_document.github_dev_assume_role.json
}

resource "aws_iam_role_policy_attachment" "terraform_dev_state_access" {
  role       = aws_iam_role.terraform_dev_deployment.name
  policy_arn = aws_iam_policy.terraform_dev_state_access.arn
}