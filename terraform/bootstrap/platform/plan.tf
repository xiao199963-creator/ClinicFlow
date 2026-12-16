locals {
  state_bucket_arn = "arn:aws:s3:::${var.state_bucket_name}"
  plan_states      = [for env in ["dev", "staging", "prod"] : "${local.state_bucket_arn}/${env}/terraform.tfstate"]

  # GitHub's immutable subject for this personal repository includes both IDs.
  github_owner_id      = "245407297"
  github_repository_id = "1436513858"
  github_names         = split("/", var.github_repository)
  plan_subject         = "repo:${local.github_names[0]}@${local.github_owner_id}/${local.github_names[1]}@${local.github_repository_id}:pull_request"
}

resource "aws_iam_role" "plan" {
  name = "clinicflow-plan-readonly"
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [{
    Effect    = "Allow"
    Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
    Action    = "sts:AssumeRoleWithWebIdentity"
    Condition = { StringEquals = {
      "token.actions.githubusercontent.com:aud"      = "sts.amazonaws.com"
      "token.actions.githubusercontent.com:sub"      = local.plan_subject
      "token.actions.githubusercontent.com:actor_id" = local.github_owner_id
    } }
  }] })
}

resource "aws_iam_role_policy" "plan" {
  role = aws_iam_role.plan.id
  policy = jsonencode({ Version = "2012-10-17", Statement = [
    # The S3 backend lists its default workspace prefix during init.
    { Effect    = "Allow", Action = "s3:ListBucket", Resource = local.state_bucket_arn,
      Condition = { StringEquals = { "s3:prefix" = "env:/" } }
    },
    { Effect = "Allow", Action = "s3:GetObject", Resource = local.plan_states },
    { Effect = "Allow", Action = "kms:Decrypt", Resource = module.ecr.shared_kms_key_arn,
      Condition = { StringEquals = {
        "kms:ViaService"                   = "s3.${var.aws_region}.amazonaws.com"
        "kms:EncryptionContext:aws:s3:arn" = local.plan_states
      } }
    },
    { Effect   = "Allow", Action = ["budgets:ViewBudget", "budgets:ListTagsForResource"],
      Resource = "arn:aws:budgets::${var.aws_account_id}:budget/${var.budget_name}"
    }
  ] })
}
