variable "region" {
  description = "AWS Region."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the cluster's IAM OIDC provider (from the EKS module)."
  type        = string
}

variable "oidc_issuer_url" {
  description = "Cluster OIDC issuer URL, with or without https://."
  type        = string
}

variable "operator_trusted_role_name" {
  description = "The only role allowed to assume the operator: the owner's bootstrap role."
  type        = string
}

variable "vpc_id" {
  description = "VPC of the cluster."
  type        = string
}

variable "db_subnet_group_name" {
  description = "Existing DB subnet group (P2 network module). A name known in a first plan."
  type        = string
}

variable "node_security_group_id" {
  description = "EKS node security group; the only source allowed on 5432."
  type        = string
}

variable "engine_version" {
  description = "PostgreSQL version of the shared instance (VERSION_MATRIX, P4 pins)."
  type        = string
  default     = "17.11"
}

variable "prefix" {
  description = "Name prefix of every recovery instance and snapshot."
  type        = string
  default     = "zero-drift-recovery-"

  validation {
    condition     = var.prefix == "zero-drift-recovery-"
    error_message = "The prefix is part of the IAM boundary and of the guards in recovery.py."
  }
}
