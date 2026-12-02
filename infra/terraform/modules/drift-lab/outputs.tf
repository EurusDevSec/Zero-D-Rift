# Role ARNs hold the account ID, so they are not exported to the root outputs;
# the window runbook reads them with aws iam get-role.
output "provider_role_name" {
  description = "provider-aws-ec2 IRSA role name."
  value       = aws_iam_role.provider.name
}

output "injector_role_name" {
  description = "Drift injector role name."
  value       = aws_iam_role.injector.name
}

output "trust_subject" {
  description = "The only Kubernetes subject the provider role trusts."
  value       = local.subject
}

output "provider_trust" {
  description = "Provider trust policy as an object (for tests)."
  value       = local.provider_trust
}

output "injector_trust" {
  description = "Injector trust policy as an object (for tests)."
  value       = local.injector_trust
}

output "policies" {
  description = "Inline policy statements by policy name (for tests)."
  value       = local.policies
}
