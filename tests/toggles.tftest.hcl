# Root-level tests: the control catalog and the three toggle mechanisms
# (profile level, module switches, individual controls).

mock_provider "aws" {
  source = "./tests/mocks"
}

variables {
  home_region = "eu-west-1"
  regions     = ["eu-west-1", "us-east-1"]

  iam = {
    security_contact = {
      name  = "Security Operations"
      title = "SOC"
      email = "security@example.com"
      phone = "+44 20 7946 0000"
    }
  }

  monitoring = {
    alarm_subscriptions = [{ protocol = "email", endpoint = "security@example.com" }]
  }
}

run "catalog_matches_the_benchmark" {
  command = plan

  assert {
    condition     = length(output.control_status) == 94
    error_message = "CIS AWS Foundations Benchmark v7.1.0 has 94 recommendations; controls.yaml must list all of them."
  }

  assert {
    condition     = alltrue([for c in values(output.control_status) : contains([1, 2], c.level)])
    error_message = "Every control must be Level 1 or Level 2."
  }

  assert {
    condition     = alltrue([for c in values(output.control_status) : (c.status == "manual") == (c.module == null)])
    error_message = "Exactly the manual controls have no owning module."
  }

  assert {
    condition     = sum(values(output.compliance_summary)) == 94
    error_message = "The compliance summary must account for every control."
  }
}

run "default_configuration" {
  assert {
    condition     = output.compliance_summary["enforced"] == 38 && output.compliance_summary["detected"] == 20 && output.compliance_summary["manual"] == 24
    error_message = "Level 2 defaults: 38 enforced, 20 detected, 24 manual."
  }

  assert {
    condition     = output.compliance_summary["module-disabled"] == 12
    error_message = "organizations and machine_learning are off by default, leaving their 11 controls plus the Bedrock trail selector (7.4.1) module-disabled."
  }

  assert {
    condition     = output.control_status["2.1.1"].status == "module-disabled" && output.control_status["7.4.1"].status == "module-disabled"
    error_message = "Controls of disabled modules must be reported, including the cross-module control 7.4.1."
  }

  assert {
    condition     = length(output.alarm_arns) == 15
    error_message = "All fifteen section 5 alarms must be deployed by default."
  }

  assert {
    condition     = output.audit_bucket_names.cloudtrail == "cis-cloudtrail-123456789012-eu-west-1" && output.audit_bucket_names.access_logs == "cis-access-logs-123456789012-eu-west-1"
    error_message = "Audit buckets must follow the naming convention."
  }

  assert {
    condition     = length(output.bedrock_guardrails) == 0 && length(output.budget_names) == 0 && output.cost_anomaly_monitor_arn == null
    error_message = "No Bedrock or FinOps resources may exist while those modules are off."
  }
}

run "level_1_profile_drops_level_2_controls" {
  variables {
    cis_profile_level = 1
  }

  assert {
    condition     = alltrue([for c in values(output.control_status) : c.status == "out-of-profile" if c.level == 2 && c.module != null])
    error_message = "Every deployable Level 2 control must be out-of-profile at Level 1."
  }

  assert {
    condition     = output.control_status["4.1"].status == "enforced" && output.control_status["4.2"].status == "out-of-profile"
    error_message = "Level 1 keeps the trail (4.1) and drops log file validation (4.2)."
  }

  assert {
    condition     = length(output.kms_key_arns) == 0
    error_message = "The CMK (4.5) is Level 2 and must not exist at Level 1."
  }

  assert {
    condition     = toset(keys(output.alarm_arns)) == toset(["5.2", "5.3", "5.4", "5.5", "5.8", "5.12", "5.13", "5.14", "5.15"])
    error_message = "At Level 1 only the nine Level 1 alarms remain."
  }

  assert {
    condition     = length(output.securityhub_regions) == 0
    error_message = "Security Hub (5.16) is Level 2."
  }
}

run "individual_controls_can_be_disabled" {
  variables {
    disabled_controls = ["4.3", "5.1", "2.4"]
  }

  assert {
    condition     = alltrue([for id in ["4.3", "5.1", "2.4"] : output.control_status[id].status == "disabled"])
    error_message = "Disabled controls must be reported as disabled."
  }

  assert {
    condition     = output.audit_bucket_names.config == null && !contains(keys(output.alarm_arns), "5.1")
    error_message = "Disabled controls must not deploy resources."
  }

  assert {
    condition     = !contains(keys(output.config_rule_names), "eu-west-1/iam-root-access-key-check")
    error_message = "A disabled detective control must not deploy its AWS Config rule."
  }
}

run "modules_can_be_disabled" {
  variables {
    enabled_modules = {
      iam        = false
      storage    = false
      networking = false
      compute    = false
      security   = false
    }
  }

  assert {
    condition     = output.support_role_arn == null && length(output.access_analyzer_arns) == 0 && length(output.config_rule_names) == 0
    error_message = "Disabled modules must deploy nothing."
  }

  assert {
    condition     = output.control_status["2.8"].status == "module-disabled" && output.control_status["4.1"].status == "enforced"
    error_message = "Only controls of disabled modules change status."
  }
}

run "monitoring_follows_the_trail" {
  variables {
    disabled_controls = ["4.1"]
  }

  expect_failures = [check.monitoring_has_a_trail]

  assert {
    condition     = output.alarm_sns_topic_arn == null && output.control_status["5.3"].status == "module-disabled"
    error_message = "Without a trail (and without an external log group) no alarms can be deployed."
  }
}

run "monitoring_accepts_an_external_trail" {
  variables {
    enabled_modules = { logging = false }
    monitoring = {
      cloudtrail_log_group_name = "/org/cloudtrail"
      alarm_subscriptions       = [{ protocol = "email", endpoint = "security@example.com" }]
    }
  }

  assert {
    condition     = length(output.alarm_arns) == 15 && output.cloudtrail_arn == null
    error_message = "Alarms must deploy against an externally managed trail log group."
  }
}

run "all_modules_enabled" {
  variables {
    enabled_modules = {
      organizations    = true
      machine_learning = true
    }
    vpcs = {
      app = {
        vpc_id          = "vpc-0123456789abcdef0"
        region          = "eu-west-1"
        cidr_blocks     = ["10.0.0.0/16"]
        subnet_ids      = ["subnet-0123456789abcdef0"]
        route_table_ids = ["rtb-0123456789abcdef0"]
      }
    }
    machine_learning = {
      endpoint_allowed_principal_arns = ["arn:aws:iam::123456789012:role/app"]
    }
  }

  assert {
    condition     = !contains(keys(output.compliance_summary), "module-disabled") && !contains(keys(output.compliance_summary), "disabled")
    error_message = "With every module on at Level 2, nothing may be disabled."
  }

  assert {
    condition     = output.compliance_summary["enforced"] == 50 && output.compliance_summary["detected"] == 20
    error_message = "Full deployment: 50 enforced and 20 detected controls."
  }

  assert {
    condition     = length(output.bedrock_guardrails) == 2 && contains(keys(output.flow_log_ids), "app")
    error_message = "Bedrock guardrails and per-VPC controls must be deployed."
  }
}

run "finops_is_opt_in" {
  variables {
    enabled_modules = { finops = true }
    finops = {
      monthly_budget_usd  = 2000
      notification_emails = ["finops@example.com"]
    }
    logging = {
      s3_log_transition_days = 90
      s3_log_expiration_days = 2555
    }
  }

  assert {
    condition     = output.budget_names == tolist(["cis-monthly-account"]) && output.cost_anomaly_monitor_arn != null
    error_message = "Enabling finops must deploy the budget and the anomaly monitor."
  }

  assert {
    condition     = output.compliance_summary["enforced"] == 38
    error_message = "FinOps is not a CIS control and must not change the compliance view."
  }
}

run "rejects_unknown_control_id" {
  command = plan

  variables {
    disabled_controls = ["9.9"]
  }

  expect_failures = [var.disabled_controls]
}

run "rejects_disabling_a_manual_control" {
  command = plan

  variables {
    disabled_controls = ["2.2"]
  }

  expect_failures = [var.disabled_controls]
}

run "rejects_invalid_profile_level" {
  command = plan

  variables {
    cis_profile_level = 3
  }

  expect_failures = [var.cis_profile_level]
}

run "rejects_regions_without_home_region" {
  command = plan

  variables {
    regions = ["us-east-1"]
  }

  expect_failures = [var.regions]
}

run "rejects_invalid_name_prefix" {
  command = plan

  variables {
    name_prefix = "CIS_Baseline"
  }

  expect_failures = [var.name_prefix]
}

run "rejects_malformed_vpc_id" {
  command = plan

  variables {
    vpcs = {
      app = { vpc_id = "my-vpc", region = "eu-west-1" }
    }
  }

  expect_failures = [var.vpcs]
}
