locals {
  dev_state_key = "dev/terraform.tfstate"
  dev_lock_key  = "${local.dev_state_key}.tflock"
}

data "aws_iam_policy_document" "terraform_dev_state_access" {
  statement {
    sid = "ListDevState"

    actions = [
      "s3:ListBucket"
    ]

    condition {
      test     = "StringEquals"
      variable = "s3:prefix"

      values = [
        local.dev_state_key
      ]
    }

    resources = [
      aws_s3_bucket.terraform_state_bucket.arn
    ]
  }

  statement {
    sid = "ManageDevState"
    actions = [
      "s3:GetObject", "s3:PutObject"
    ]

    resources = [
      "${aws_s3_bucket.terraform_state_bucket.arn}/${local.dev_state_key}",
    ]

  }

  statement {
    sid = "ManageDevStateLock"
    actions = [
      "s3:GetObject", "s3:PutObject", "s3:DeleteObject"
    ]

    resources = [
      "${aws_s3_bucket.terraform_state_bucket.arn}/${local.dev_lock_key}"
    ]

  }
}

resource "aws_iam_policy" "terraform_dev_state_access" {
  name        = "${var.project_name}-terraform-dev-state-access"
  path        = "/"
  policy      = data.aws_iam_policy_document.terraform_dev_state_access.json
  description = "Grants least-privilege access to development Terraform state and its associated lock file."
}