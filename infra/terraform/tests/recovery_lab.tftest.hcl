# P8 recovery-lab contract tests (DRF-95, SPEC-P8 P8-T3.1). Mock providers only.
# The inline policies must equal tests/p8_recovery_policies.json, the same file
# plan_assert.sh check 23 compares with a real plan.
mock_provider "aws" {
  source = "./tests/mocks"
}
mock_provider "tls" {
  source = "./tests/mocks"
}

variables {
  run_id                       = "P8-TEST-20261204-01"
  expires_at                   = "2026-12-04T12:00:00Z"
  endpoint_public_access_cidrs = ["203.0.113.10/32"] # TEST-NET-3, documentation range
}

run "default_has_no_recovery_lab" {
  command = apply

  assert {
    condition     = output.recovery_lab == null && length(module.recovery_lab) == 0
    error_message = "The recovery lab must not exist unless enable_recovery_lab = true."
  }
}

run "window_policies_are_the_approved_ones" {
  command = apply

  variables {
    enable_recovery_lab = true
  }

  # The subnet group ARN holds the group's name, a mock here.
  assert {
    condition = jsonencode(module.recovery_lab[0].policies) == jsonencode(jsondecode(replace(replace(
      file("tests/p8_recovery_policies.json"), "ACCT", "000000000000"),
      ":subgrp:zero-drift\"", ":subgrp:${module.network.db_subnet_group_name}\"")).policies
    )
    error_message = "Recovery policies differ from tests/p8_recovery_policies.json (update both only with a reviewed reason)."
  }

  assert {
    condition = (
      module.recovery_lab[0].operator_trust.Statement[0].Principal.AWS == "arn:aws:iam::000000000000:role/zero-drift-bootstrap" &&
      alltrue([for k, t in module.recovery_lab[0].pod_trust :
      t.Statement[0].Condition.StringEquals["oidc.eks.us-east-1.amazonaws.com/id/TEST:sub"] == "system:serviceaccount:zdr-recovery:recovery-${k}"])
    )
    error_message = "Operator trusts only the bootstrap role; each Pod role trusts exactly its ServiceAccount."
  }

  # Guard: the workflow can never delete the source or touch the shared database.
  assert {
    condition = alltrue(flatten([for s in module.recovery_lab[0].policies["p8-recovery-operator"] : [
      for r in s.Resource : strcontains(r, ":db:zero-drift-recovery-zdr-") || strcontains(r, ":snapshot:zero-drift-recovery-zdr-")
    ] if s.Sid == "DeleteTrial"]))
    error_message = "Delete is allowed only on trial instances and snapshots."
  }
}
