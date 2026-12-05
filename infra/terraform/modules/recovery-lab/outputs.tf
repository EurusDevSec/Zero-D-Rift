# Endpoint and ARNs stay out of the root outputs; the runbook scripts describe the
# instance by name.
output "source_identifier" {
  description = "Source instance identifier."
  value       = aws_db_instance.source.identifier
}

output "policies" {
  description = "Inline policy statements by policy name (for tests)."
  value       = local.policies
}

output "pod_trust" {
  description = "Pod role trust policies (for tests)."
  value       = local.pod_trust
}

output "operator_trust" {
  description = "Operator trust policy (for tests)."
  value       = local.operator_trust
}
