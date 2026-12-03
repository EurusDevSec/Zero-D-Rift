# P8 recovery lab (SPEC-P8 P8-T3.1, D5, D9, ADR-0011). Terraform owns the source
# instance, its security group and three roles. The recovery workflow
# (experiments/recovery/recover.sh) owns each trial's snapshot and restored instance:
# they are not in this state, so inventory.sh counts them.
#
#   operator  assumed from the owner's session. Snapshots the source; restores and
#             deletes only instances and snapshots named <prefix>zdr-*. It can never
#             delete the source, and the shared database is outside every ARN.
#   tools     recovery-tools Pod: source master secret (once, init) and the one
#             recovery secret.
#   app       recovery-app Pod: reads the one recovery secret.
#
# Policies are built from names, so a first plan shows them in full, except the one
# that holds the RDS-managed master secret ARN (made with the instance).

data "aws_caller_identity" "this" {}

locals {
  issuer_host = trimprefix(var.oidc_issuer_url, "https://")
  account     = data.aws_caller_identity.this.account_id
  rds         = "arn:aws:rds:${var.region}:${local.account}"
  trial_db    = "${local.rds}:db:${var.prefix}zdr-*"
  trial_snap  = "${local.rds}:snapshot:${var.prefix}zdr-*"
  source_name = "${var.prefix}source"
  app_secret  = "arn:aws:secretsmanager:${var.region}:${local.account}:secret:zero-drift/recovery/app-??????"
  subjects = {
    tools = "system:serviceaccount:zdr-recovery:recovery-tools"
    app   = "system:serviceaccount:zdr-recovery:recovery-app"
  }

  pod_trust = { for k, subject in local.subjects : k => {
    Version = "2012-10-17"
    Statement = [{
      Sid       = "OneServiceAccountOnly"
      Effect    = "Allow"
      Principal = { Federated = var.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = { StringEquals = {
        "${local.issuer_host}:sub" = subject
        "${local.issuer_host}:aud" = "sts.amazonaws.com"
      } }
    }]
  } }

  operator_trust = {
    Version = "2012-10-17"
    Statement = [{
      Sid       = "OwnerSessionOnly"
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${local.account}:role/${var.operator_trusted_role_name}" }
      Action    = "sts:AssumeRole"
    }]
  }

  policies = {
    "p8-recovery-operator" = [
      {
        Sid      = "SnapshotSource"
        Effect   = "Allow"
        Action   = ["rds:CreateDBSnapshot"]
        Resource = ["${local.rds}:db:${local.source_name}", local.trial_snap]
      },
      {
        Sid    = "RestoreTrial"
        Effect = "Allow"
        Action = ["rds:RestoreDBInstanceFromDBSnapshot"]
        Resource = [
          local.trial_db,
          "${local.rds}:og:default:postgres-17",
          "${local.rds}:pg:default.postgres17",
          local.trial_snap,
          "${local.rds}:subgrp:${var.db_subnet_group_name}",
        ]
      },
      {
        Sid      = "TagTrial"
        Effect   = "Allow"
        Action   = ["rds:AddTagsToResource"]
        Resource = [local.trial_db, local.trial_snap]
      },
      {
        Sid      = "DeleteTrial"
        Effect   = "Allow"
        Action   = ["rds:DeleteDBInstance", "rds:DeleteDBSnapshot"]
        Resource = [local.trial_db, local.trial_snap]
      },
      {
        Sid    = "ReadOnly"
        Effect = "Allow"
        Action = [
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSubnets",
          "ec2:DescribeVpcs",
          "rds:DescribeDBInstances",
          "rds:DescribeDBSnapshots",
          "rds:ListTagsForResource",
        ]
        Resource = ["*"]
      },
    ]

    "p8-recovery-tools" = [{
      Sid    = "ManageRecoverySecret"
      Effect = "Allow"
      Action = [
        "secretsmanager:CreateSecret",
        "secretsmanager:DeleteSecret",
        "secretsmanager:GetSecretValue",
        "secretsmanager:PutSecretValue",
        "secretsmanager:TagResource",
      ]
      Resource = [local.app_secret]
    }]

    "p8-recovery-app" = [{
      Sid      = "ReadRecoverySecret"
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = [local.app_secret]
    }]
  }
}

resource "aws_security_group" "db" {
  name        = "${var.prefix}db"
  description = "P8 recovery database: 5432 from the EKS node security group only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.prefix}db" }
}

resource "aws_vpc_security_group_ingress_rule" "postgres_from_nodes" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from EKS nodes (Pods share the node SG)"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = var.node_security_group_id
  tags                         = { Name = "${var.prefix}db-from-nodes" }
}

# Same shape as the shared instance (D9, SPEC-P4 D2).
resource "aws_db_instance" "source" {
  identifier     = local.source_name
  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = "db.t4g.micro"

  allocated_storage     = 20
  max_allocated_storage = 0
  storage_type          = "gp3"
  storage_encrypted     = true

  username                    = "zdr_master"
  manage_master_user_password = true
  port                        = 5432

  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = [aws_security_group.db.id]
  parameter_group_name   = "default.postgres17"
  publicly_accessible    = false
  multi_az               = false
  network_type           = "IPV4"
  ca_cert_identifier     = "rds-ca-rsa2048-g1"

  iam_database_authentication_enabled = false
  performance_insights_enabled        = false
  monitoring_interval                 = 0

  backup_retention_period  = 0
  delete_automated_backups = true
  skip_final_snapshot      = true
  deletion_protection      = false
  copy_tags_to_snapshot    = true

  auto_minor_version_upgrade  = false
  allow_major_version_upgrade = false
  apply_immediately           = true

  tags = { Name = local.source_name, "zero-drift.io/lab" = "recovery" }
}

resource "aws_iam_role" "operator" {
  name                 = "zero-drift-p8-recovery-operator"
  description          = "P8 recovery workflow, assumed from the owner session; trial snapshots and instances only."
  assume_role_policy   = jsonencode(local.operator_trust)
  max_session_duration = 3600
}

resource "aws_iam_role" "pod" {
  for_each = local.subjects

  name                 = "zero-drift-p8-recovery-${each.key}"
  description          = "P8 recovery ${each.key} Pod via IRSA; the recovery secret only."
  assume_role_policy   = jsonencode(local.pod_trust[each.key])
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "operator" {
  name   = "p8-recovery-operator"
  role   = aws_iam_role.operator.name
  policy = jsonencode({ Version = "2012-10-17", Statement = local.policies["p8-recovery-operator"] })
}

resource "aws_iam_role_policy" "pod" {
  for_each = local.subjects

  name   = "p8-recovery-${each.key}"
  role   = aws_iam_role.pod[each.key].name
  policy = jsonencode({ Version = "2012-10-17", Statement = local.policies["p8-recovery-${each.key}"] })
}

resource "aws_iam_role_policy" "master" {
  name = "p8-recovery-master"
  role = aws_iam_role.pod["tools"].name
  policy = jsonencode({ Version = "2012-10-17", Statement = [{
    Sid      = "ReadSourceMasterSecret"
    Effect   = "Allow"
    Action   = ["secretsmanager:GetSecretValue"]
    Resource = [aws_db_instance.source.master_user_secret[0].secret_arn]
  }] })
}
