variable "region" {
  description = "AWS Region of the lab group."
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

variable "provider_role_name" {
  description = "IRSA role of provider-aws-ec2; must keep the zero-drift-p8- prefix."
  type        = string
  default     = "zero-drift-p8-crossplane-ec2"

  validation {
    condition     = startswith(var.provider_role_name, "zero-drift-p8-")
    error_message = "provider_role_name must start with zero-drift-p8-."
  }
}

variable "injector_role_name" {
  description = "Drift injector role; must keep the zero-drift-p8- prefix."
  type        = string
  default     = "zero-drift-p8-drift-injector"

  validation {
    condition     = startswith(var.injector_role_name, "zero-drift-p8-")
    error_message = "injector_role_name must start with zero-drift-p8-."
  }
}

variable "injector_trusted_role_name" {
  description = "The only role allowed to assume the injector: the owner's bootstrap role."
  type        = string
}

variable "provider_namespace" {
  description = "Namespace of the provider ServiceAccount."
  type        = string
  default     = "crossplane-system"
}

variable "provider_service_account" {
  description = "ServiceAccount name fixed by the DeploymentRuntimeConfig in gitops/drift-lab."
  type        = string
  default     = "provider-aws-ec2"
}

variable "lab_tag_key" {
  description = "Tag key that marks a lab Security Group."
  type        = string
  default     = "zero-drift.io/lab"
}

variable "lab_tag_value" {
  description = "Tag value that marks a lab Security Group."
  type        = string
  default     = "drift-sg"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.lab_tag_value)) && !strcontains(var.lab_tag_value, "*")
    error_message = "lab_tag_value must be a plain lowercase value, no wildcard."
  }
}

variable "vpc_name_tag" {
  description = "Name tag of the project VPC; the only VPC where a lab group may be created."
  type        = string
}

variable "project_tag" {
  description = "Project tag of the project VPC."
  type        = string
  default     = "Zero-D-Rift"
}
