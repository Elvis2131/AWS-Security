# Unit tests: modules/organizations (CIS 2.1.1, 2.1.2, 2.1.6)

mock_provider "aws" {
  source = "./tests/mocks"
}

variables {
  context = {
    account_id  = "123456789012"
    home_region = "eu-west-1"
    regions     = ["eu-west-1", "us-east-1"]
  }
}

run "defaults" {
  module {
    source = "./modules/organizations"
  }

  variables {
    guardrail_target_ids     = ["r-ab12"]
    delegated_administrators = { "cloudtrail.amazonaws.com" = "111122223333" }
  }

  assert {
    condition     = aws_iam_organizations_features.this[0].enabled_features == toset(["RootCredentialsManagement", "RootSessions"])
    error_message = "CIS 2.1.1: centralized root access must enable both features by default."
  }

  assert {
    condition     = [for s in jsondecode(output.guardrail_policy_json).Statement : s.Sid] == ["DenyLeavingOrganization", "ProtectSecurityServices", "DenyRootUser"]
    error_message = "CIS 2.1.2: the baseline guardrail must carry its three default statements."
  }

  assert {
    condition     = alltrue([for s in jsondecode(output.guardrail_policy_json).Statement : s.Effect == "Deny"])
    error_message = "CIS 2.1.2: a guardrail SCP may only contain Deny statements."
  }

  assert {
    condition     = aws_organizations_policy_attachment.guardrail["r-ab12"].target_id == "r-ab12"
    error_message = "CIS 2.1.2: the guardrail must be attached to each target."
  }

  assert {
    condition     = output.delegated_administrators["cloudtrail.amazonaws.com"] == "111122223333"
    error_message = "CIS 2.1.6: delegated administrators must be registered."
  }
}

run "region_restriction_and_exemptions" {
  module {
    source = "./modules/organizations"
  }

  variables {
    guardrail_allowed_regions       = ["eu-west-1", "eu-west-2"]
    guardrail_exempt_principal_arns = ["arn:aws:iam::*:role/platform-admin"]
    guardrail_deny_root_user        = false
  }

  assert {
    condition     = [for s in jsondecode(output.guardrail_policy_json).Statement : s.Sid] == ["DenyLeavingOrganization", "ProtectSecurityServices", "DenyUnapprovedRegions"]
    error_message = "The region statement must be added and the root-user statement removed."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(output.guardrail_policy_json).Statement :
      s.Condition.ArnNotLike["aws:PrincipalArn"] == ["arn:aws:iam::*:role/platform-admin"]
    ])
    error_message = "Exempt principals must be excluded from every statement."
  }

  assert {
    condition     = jsondecode(output.guardrail_policy_json).Statement[2].Condition.StringNotEquals["aws:RequestedRegion"] == ["eu-west-1", "eu-west-2"]
    error_message = "The region statement must list the allowed regions."
  }
}

run "controls_can_be_switched_off" {
  module {
    source = "./modules/organizations"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "2.1.1" = false, "2.1.2" = false, "2.1.6" = false }
    }
    guardrail_target_ids     = ["r-ab12"]
    delegated_administrators = { "cloudtrail.amazonaws.com" = "111122223333" }
  }

  assert {
    condition = (
      length(aws_iam_organizations_features.this) == 0 && output.guardrail_policy_id == null &&
      length(aws_organizations_policy_attachment.guardrail) == 0 && length(output.delegated_administrators) == 0
    )
    error_message = "Disabled organization controls must deploy nothing."
  }
}

run "rejects_invalid_targets" {
  command = plan

  module {
    source = "./modules/organizations"
  }

  variables {
    guardrail_target_ids = ["production"]
  }

  expect_failures = [var.guardrail_target_ids]
}

run "rejects_invalid_delegated_administrator" {
  command = plan

  module {
    source = "./modules/organizations"
  }

  variables {
    delegated_administrators = { "cloudtrail" = "1234" }
  }

  expect_failures = [var.delegated_administrators]
}
