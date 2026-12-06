# Unit tests: modules/security (CIS 5.16 and AWS Config detective rules)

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

run "defaults_meet_the_benchmark" {
  module {
    source = "./modules/security"
  }

  assert {
    condition     = output.securityhub_regions == tolist(["eu-west-1", "us-east-1"])
    error_message = "CIS 5.16: Security Hub must be enabled in every configured region."
  }

  assert {
    condition     = contains(output.securityhub_standard_arns, "arn:aws:securityhub:us-east-1::standards/cis-aws-foundations-benchmark/v/3.0.0")
    error_message = "The CIS standard must be subscribed in each region."
  }

  assert {
    condition     = contains(keys(output.config_rule_names), "eu-west-1/iam-root-access-key-check") && !contains(keys(output.config_rule_names), "us-east-1/iam-root-access-key-check")
    error_message = "Account-global rules must be deployed once, in the home region."
  }

  assert {
    condition     = contains(keys(output.config_rule_names), "eu-west-1/rds-storage-encrypted") && contains(keys(output.config_rule_names), "us-east-1/rds-storage-encrypted")
    error_message = "Regional rules must be deployed in every configured region."
  }

  assert {
    condition     = jsondecode(aws_config_config_rule.this["eu-west-1/iam-user-unused-credentials-check"].input_parameters).maxCredentialUsageAge == "45"
    error_message = "CIS 2.11: unused credentials must be flagged after 45 days."
  }

  assert {
    condition     = jsondecode(aws_config_config_rule.this["eu-west-1/access-keys-rotated"].input_parameters).maxAccessKeyAge == "90"
    error_message = "CIS 2.12: access keys must be flagged after 90 days."
  }

  assert {
    condition     = jsondecode(aws_config_config_rule.this["eu-west-1/restricted-common-ports"].input_parameters) == { blockedPort1 = "22", blockedPort2 = "3389", blockedPort3 = "445" }
    error_message = "CIS 6.1.2/6.3/6.4: ports 22, 3389 and 445 must be restricted."
  }

  assert {
    condition     = length(output.detected_controls) == 27
    error_message = "Every control with a detective rule must be reported as detected."
  }
}

run "every_detective_control_maps_to_its_managed_rule" {
  module {
    source = "./modules/security"
  }

  assert {
    condition = alltrue([
      for name, expected in {
        "iam-root-access-key-check"                   = { control = "2.4", identifier = "IAM_ROOT_ACCESS_KEY_CHECK" }
        "root-account-mfa-enabled"                    = { control = "2.5", identifier = "ROOT_ACCOUNT_MFA_ENABLED" }
        "root-account-hardware-mfa-enabled"           = { control = "2.6", identifier = "ROOT_ACCOUNT_HARDWARE_MFA_ENABLED" }
        "mfa-enabled-for-iam-console-access"          = { control = "2.10", identifier = "MFA_ENABLED_FOR_IAM_CONSOLE_ACCESS" }
        "iam-user-unused-credentials-check"           = { control = "2.11", identifier = "IAM_USER_UNUSED_CREDENTIALS_CHECK" }
        "access-keys-rotated"                         = { control = "2.12", identifier = "ACCESS_KEYS_ROTATED" }
        "iam-user-no-policies-check"                  = { control = "2.13", identifier = "IAM_USER_NO_POLICIES_CHECK" }
        "iam-policy-no-statements-with-admin-access"  = { control = "2.14", identifier = "IAM_POLICY_NO_STATEMENTS_WITH_ADMIN_ACCESS" }
        "ec2-instance-profile-attached"               = { control = "2.16", identifier = "EC2_INSTANCE_PROFILE_ATTACHED" }
        "s3-bucket-ssl-requests-only"                 = { control = "3.1.1", identifier = "S3_BUCKET_SSL_REQUESTS_ONLY" }
        "s3-bucket-mfa-delete-enabled"                = { control = "3.1.2", identifier = "S3_BUCKET_MFA_DELETE_ENABLED" }
        "s3-bucket-level-public-access-prohibited"    = { control = "3.1.4", identifier = "S3_BUCKET_LEVEL_PUBLIC_ACCESS_PROHIBITED" }
        "rds-storage-encrypted"                       = { control = "3.2.1", identifier = "RDS_STORAGE_ENCRYPTED" }
        "rds-automatic-minor-version-upgrade-enabled" = { control = "3.2.2", identifier = "RDS_AUTOMATIC_MINOR_VERSION_UPGRADE_ENABLED" }
        "rds-instance-public-access-check"            = { control = "3.2.3", identifier = "RDS_INSTANCE_PUBLIC_ACCESS_CHECK" }
        "rds-multi-az-support"                        = { control = "3.2.4", identifier = "RDS_MULTI_AZ_SUPPORT" }
        "rds-instance-deletion-protection-enabled"    = { control = "3.2.5", identifier = "RDS_INSTANCE_DELETION_PROTECTION_ENABLED" }
        "efs-encrypted-check"                         = { control = "3.3.1", identifier = "EFS_ENCRYPTED_CHECK" }
        "cmk-backing-key-rotation-enabled"            = { control = "4.6", identifier = "CMK_BACKING_KEY_ROTATION_ENABLED" }
        "vpc-flow-logs-enabled"                       = { control = "4.7", identifier = "VPC_FLOW_LOGS_ENABLED" }
        "ec2-ebs-encryption-by-default"               = { control = "6.1.1", identifier = "EC2_EBS_ENCRYPTION_BY_DEFAULT" }
        "restricted-common-ports"                     = { control = "6.1.2", identifier = "RESTRICTED_INCOMING_TRAFFIC" }
        "nacl-no-unrestricted-ssh-rdp"                = { control = "6.2", identifier = "NACL_NO_UNRESTRICTED_SSH_RDP" }
        "vpc-default-security-group-closed"           = { control = "6.5", identifier = "VPC_DEFAULT_SECURITY_GROUP_CLOSED" }
        "ec2-imdsv2-check"                            = { control = "6.7", identifier = "EC2_IMDSV2_CHECK" }
      } :
      aws_config_config_rule.this["eu-west-1/${name}"].source[0].source_identifier == expected.identifier &&
      contains(split(", ", trimprefix(aws_config_config_rule.this["eu-west-1/${name}"].description, "CIS ")), expected.control)
    ])
    error_message = "Each detective control must deploy the expected AWS managed rule and name its control."
  }

  assert {
    condition     = length([for key in keys(aws_config_config_rule.this) : key if startswith(key, "eu-west-1/")]) == 25
    error_message = "The table above must cover every rule: 25 rules are expected in the home region."
  }
}

run "a_shared_rule_survives_until_all_its_controls_are_off" {
  module {
    source = "./modules/security"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "6.3" = false, "6.4" = false }
    }
  }

  assert {
    condition     = jsondecode(aws_config_config_rule.this["eu-west-1/restricted-common-ports"].input_parameters) == { blockedPort1 = "445" }
    error_message = "With 6.3 and 6.4 off, only the CIFS port (6.1.2) must remain restricted."
  }
}

run "controls_can_be_switched_off" {
  module {
    source = "./modules/security"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "5.16" = false, "2.4" = false, "6.1.2" = false, "6.3" = false, "6.4" = false }
    }
  }

  assert {
    condition     = length(output.securityhub_regions) == 0 && length(output.securityhub_standard_arns) == 0
    error_message = "5.16 off: Security Hub must not be enabled."
  }

  assert {
    condition     = !contains(keys(output.config_rule_names), "eu-west-1/iam-root-access-key-check") && !contains(keys(output.config_rule_names), "eu-west-1/restricted-common-ports")
    error_message = "Rules whose controls are all disabled must not be deployed."
  }
}

run "config_rules_can_be_switched_off_together" {
  module {
    source = "./modules/security"
  }

  variables {
    config_rules_enabled = false
  }

  assert {
    condition     = length(output.config_rule_names) == 0 && length(output.securityhub_regions) == 2
    error_message = "config_rules_enabled = false must remove every rule and keep Security Hub."
  }
}

run "rejects_lenient_credential_age" {
  command = plan

  module {
    source = "./modules/security"
  }

  variables {
    max_unused_credential_days = 90
  }

  expect_failures = [var.max_unused_credential_days]
}

run "rejects_lenient_key_age" {
  command = plan

  module {
    source = "./modules/security"
  }

  variables {
    max_access_key_age_days = 180
  }

  expect_failures = [var.max_access_key_age_days]
}

run "rejects_too_many_admin_ports" {
  command = plan

  module {
    source = "./modules/security"
  }

  variables {
    additional_admin_ports = [5900, 5985, 5986]
  }

  expect_failures = [var.additional_admin_ports]
}
