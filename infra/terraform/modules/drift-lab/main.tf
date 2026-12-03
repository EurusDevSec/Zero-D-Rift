# P8 drift lab identities (SPEC-P8 P8-T2 A, D3, D4, ADR-0010). Terraform owns
# these two IAM roles; Crossplane provider-aws-ec2 owns the lab Security Group
# and its declared rule (ADR-0003: one owner per resource).
#
#   provider role: assumed by the provider-aws-ec2 Pod through IRSA. It may
#     create a Security Group only in the project VPC and only with the lab tag,
#     and change or delete only groups that carry the lab tag.
#   injector role: assumed from the owner's session (the bootstrap role). It may
#     add, revoke and modify ingress rules only on lab-tagged groups. In
#     CloudTrail it is a different actor from the controller.
#
# The VPC is matched by its tags (Name and Project), not by its ID: the ID is
# unknown in a first plan and never goes into Git. Every policy is built from
# names, the region and the account, so plan_assert.sh check 22 can compare it
# with tests/p8_approved_policies.json. Lists are sorted in that file's order.
#
# Rule resources (security-group-rule/*) carry no condition: AWS authorizes an
# Authorize/Revoke/Modify call on the group too, and the group statement needs
# the lab tag. A foreign rule added by M1 has no tag, so a tag condition on the
# rule would stop the clean-up of that rule.

data "aws_caller_identity" "this" {}

locals {
  issuer_host = trimprefix(var.oidc_issuer_url, "https://")
  account     = data.aws_caller_identity.this.account_id
  ec2_arn     = "arn:aws:ec2:${var.region}:${local.account}"
  sg_arn      = "${local.ec2_arn}:security-group/*"
  rule_arn    = "${local.ec2_arn}:security-group-rule/*"
  lab_tag     = { "aws:ResourceTag/${var.lab_tag_key}" = var.lab_tag_value }
  subject     = "system:serviceaccount:${var.provider_namespace}:${var.provider_service_account}"

  provider_trust = {
    Version = "2012-10-17"
    Statement = [{
      Sid       = "ProviderServiceAccountOnly"
      Effect    = "Allow"
      Principal = { Federated = var.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.issuer_host}:sub" = local.subject
          "${local.issuer_host}:aud" = "sts.amazonaws.com"
        }
      }
    }]
  }

  injector_trust = {
    Version = "2012-10-17"
    Statement = [{
      Sid       = "OwnerSessionOnly"
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${local.account}:role/${var.injector_trusted_role_name}" }
      Action    = "sts:AssumeRole"
    }]
  }

  policies = {
    "p8-crossplane-ec2" = [
      {
        Sid      = "CreateGroupInProjectVpc"
        Effect   = "Allow"
        Action   = ["ec2:CreateSecurityGroup"]
        Resource = ["${local.ec2_arn}:vpc/*"]
        Condition = { StringEquals = {
          "aws:ResourceTag/Name"    = var.vpc_name_tag
          "aws:ResourceTag/Project" = var.project_tag
        } }
      },
      {
        Sid       = "CreateGroupOnlyWithLabTag"
        Effect    = "Allow"
        Action    = ["ec2:CreateSecurityGroup"]
        Resource  = [local.sg_arn]
        Condition = { StringEquals = { "aws:RequestTag/${var.lab_tag_key}" = var.lab_tag_value } }
      },
      {
        Sid      = "TagOnCreate"
        Effect   = "Allow"
        Action   = ["ec2:CreateTags"]
        Resource = [local.sg_arn, local.rule_arn]
        Condition = { StringEquals = { "ec2:CreateAction" = [
          "AuthorizeSecurityGroupEgress",
          "AuthorizeSecurityGroupIngress",
          "CreateSecurityGroup",
        ] } }
      },
      {
        Sid    = "ManageLabGroupOnly"
        Effect = "Allow"
        Action = [
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:CreateTags",
          "ec2:DeleteSecurityGroup",
          "ec2:ModifySecurityGroupRules",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:UpdateSecurityGroupRuleDescriptionsEgress",
          "ec2:UpdateSecurityGroupRuleDescriptionsIngress",
        ]
        Resource  = [local.sg_arn]
        Condition = { StringEquals = local.lab_tag }
      },
      {
        Sid    = "RulesOfLabGroup"
        Effect = "Allow"
        Action = [
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:ModifySecurityGroupRules",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:UpdateSecurityGroupRuleDescriptionsEgress",
          "ec2:UpdateSecurityGroupRuleDescriptionsIngress",
        ]
        Resource = [local.rule_arn]
      },
      {
        Sid       = "TagLabRulesOnly"
        Effect    = "Allow"
        Action    = ["ec2:CreateTags"]
        Resource  = [local.rule_arn]
        Condition = { StringEquals = local.lab_tag }
      },
      {
        Sid    = "ReadOnly"
        Effect = "Allow"
        Action = [
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeSecurityGroupRules",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeTags",
          "ec2:DescribeVpcs",
        ]
        Resource = ["*"]
      },
    ]

    "p8-drift-injector" = [
      {
        Sid    = "MutateLabGroupOnly"
        Effect = "Allow"
        Action = [
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:ModifySecurityGroupRules",
          "ec2:RevokeSecurityGroupIngress",
        ]
        Resource  = [local.sg_arn]
        Condition = { StringEquals = local.lab_tag }
      },
      {
        Sid    = "RulesOfLabGroup"
        Effect = "Allow"
        Action = [
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:ModifySecurityGroupRules",
          "ec2:RevokeSecurityGroupIngress",
        ]
        Resource = [local.rule_arn]
      },
      {
        Sid      = "ReadOnly"
        Effect   = "Allow"
        Action   = ["ec2:DescribeSecurityGroupRules", "ec2:DescribeSecurityGroups"]
        Resource = ["*"]
      },
    ]
  }
}

resource "aws_iam_role" "provider" {
  name                 = var.provider_role_name
  description          = "Crossplane provider-aws-ec2 via IRSA; lab-tagged Security Groups only (SPEC-P8 D3)."
  assume_role_policy   = jsonencode(local.provider_trust)
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "provider" {
  name   = "p8-crossplane-ec2"
  role   = aws_iam_role.provider.id
  policy = jsonencode({ Version = "2012-10-17", Statement = local.policies["p8-crossplane-ec2"] })
}

resource "aws_iam_role" "injector" {
  name                 = var.injector_role_name
  description          = "P8 drift injector, assumed from the owner session; lab-tagged Security Groups only (SPEC-P8 D4)."
  assume_role_policy   = jsonencode(local.injector_trust)
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "injector" {
  name   = "p8-drift-injector"
  role   = aws_iam_role.injector.id
  policy = jsonencode({ Version = "2012-10-17", Statement = local.policies["p8-drift-injector"] })
}
