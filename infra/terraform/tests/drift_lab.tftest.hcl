# P8 drift-lab contract tests (DRF-93, SPEC-P8 P8-T2 A). Mock providers only: no AWS call.
# The inline policies must equal tests/p8_approved_policies.json, the same file
# plan_assert.sh check 22 compares with a real plan.
mock_provider "aws" {
  source = "./tests/mocks"
}
mock_provider "tls" {
  source = "./tests/mocks"
}

variables {
  run_id                       = "P8-TEST-20261203-01"
  expires_at                   = "2026-12-03T12:00:00Z"
  endpoint_public_access_cidrs = ["203.0.113.10/32"] # TEST-NET-3, documentation range
}

run "default_has_no_drift_lab" {
  command = apply

  assert {
    condition     = output.drift_lab == null && length(module.drift_lab) == 0
    error_message = "The drift-lab roles must not exist unless enable_drift_lab = true."
  }
}

run "window_roles_and_policies_are_the_approved_ones" {
  command = apply

  variables {
    enable_drift_lab = true
  }

  assert {
    condition = (
      output.drift_lab.provider_role == "zero-drift-p8-crossplane-ec2" &&
      output.drift_lab.injector_role == "zero-drift-p8-drift-injector"
    )
    error_message = "Unexpected drift-lab role names."
  }

  assert {
    condition = jsonencode(module.drift_lab[0].policies) == jsonencode(
      jsondecode(replace(file("tests/p8_approved_policies.json"), "ACCT", "000000000000")).policies
    )
    error_message = "P8 inline policies differ from tests/p8_approved_policies.json (update both only with a reviewed reason)."
  }

  assert {
    condition = (
      length(module.drift_lab[0].provider_trust.Statement) == 1 &&
      module.drift_lab[0].provider_trust.Statement[0].Action == "sts:AssumeRoleWithWebIdentity" &&
      module.drift_lab[0].provider_trust.Statement[0].Condition.StringEquals["oidc.eks.us-east-1.amazonaws.com/id/TEST:sub"] == "system:serviceaccount:crossplane-system:provider-aws-ec2" &&
      module.drift_lab[0].provider_trust.Statement[0].Condition.StringEquals["oidc.eks.us-east-1.amazonaws.com/id/TEST:aud"] == "sts.amazonaws.com"
    )
    error_message = "Provider trust must be web identity for exactly the provider-aws-ec2 ServiceAccount."
  }

  assert {
    condition = (
      length(module.drift_lab[0].injector_trust.Statement) == 1 &&
      module.drift_lab[0].injector_trust.Statement[0].Action == "sts:AssumeRole" &&
      module.drift_lab[0].injector_trust.Statement[0].Principal.AWS == "arn:aws:iam::000000000000:role/zero-drift-bootstrap"
    )
    error_message = "The injector must trust only the owner's bootstrap role."
  }

  # Guard: every statement that can change or delete a group names only the
  # lab tag; creation needs the lab tag on the request and the project VPC.
  assert {
    condition = alltrue([
      for s in module.drift_lab[0].policies["p8-crossplane-ec2"] :
      s.Condition.StringEquals["aws:ResourceTag/zero-drift.io/lab"] == "drift-sg"
      if s.Sid == "ManageLabGroupOnly" || s.Sid == "TagLabRulesOnly"
    ])
    error_message = "Provider changes to existing groups and rules need the lab tag."
  }

  assert {
    condition = alltrue(flatten([
      for p in values(module.drift_lab[0].policies) : [
        for s in p : !contains(s.Resource, "*") || alltrue([for a in s.Action : startswith(a, "ec2:Describe")])
      ]
    ]))
    error_message = "Only ec2:Describe* may use Resource \"*\"."
  }

  assert {
    condition = alltrue(flatten([
      for p in values(module.drift_lab[0].policies) : [
        for s in p : [for a in s.Action : startswith(a, "ec2:") && !strcontains(a, "*")]
      ]
    ]))
    error_message = "EC2 actions only, named one by one (no IAM, no wildcard action)."
  }
}

run "role_name_outside_prefix_is_rejected" {
  command = plan

  module {
    source = "./modules/drift-lab"
  }

  variables {
    region                     = "us-east-1"
    oidc_provider_arn          = "arn:aws:iam::000000000000:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/TEST"
    oidc_issuer_url            = "https://oidc.eks.us-east-1.amazonaws.com/id/TEST"
    injector_trusted_role_name = "zero-drift-bootstrap"
    vpc_name_tag               = "zero-drift"
    injector_role_name         = "admin-injector"
  }

  expect_failures = [var.injector_role_name]
}
