# AWS Config managed rules, keyed by rule name.
#   controls   CIS controls the rule gives evidence for
#   identifier AWS managed rule identifier
#   global     true for account-wide (IAM) rules that only need one region
#   parameters rule input parameters

locals {
  restricted_ports = concat(
    local.ctl["6.3"] || local.ctl["6.4"] ? [22, 3389] : [],
    local.ctl["6.1.2"] ? [445] : [],
    var.additional_admin_ports,
  )

  rules = {
    "iam-root-access-key-check" = {
      controls = ["2.4"], identifier = "IAM_ROOT_ACCESS_KEY_CHECK", global = true, parameters = {}
    }
    "root-account-mfa-enabled" = {
      controls = ["2.5"], identifier = "ROOT_ACCOUNT_MFA_ENABLED", global = true, parameters = {}
    }
    "root-account-hardware-mfa-enabled" = {
      controls = ["2.6"], identifier = "ROOT_ACCOUNT_HARDWARE_MFA_ENABLED", global = true, parameters = {}
    }
    "mfa-enabled-for-iam-console-access" = {
      controls = ["2.10"], identifier = "MFA_ENABLED_FOR_IAM_CONSOLE_ACCESS", global = true, parameters = {}
    }
    "iam-user-unused-credentials-check" = {
      controls   = ["2.11"], identifier = "IAM_USER_UNUSED_CREDENTIALS_CHECK", global = true
      parameters = { maxCredentialUsageAge = tostring(var.max_unused_credential_days) }
    }
    "access-keys-rotated" = {
      controls   = ["2.12"], identifier = "ACCESS_KEYS_ROTATED", global = true
      parameters = { maxAccessKeyAge = tostring(var.max_access_key_age_days) }
    }
    "iam-user-no-policies-check" = {
      controls = ["2.13"], identifier = "IAM_USER_NO_POLICIES_CHECK", global = true, parameters = {}
    }
    "iam-policy-no-statements-with-admin-access" = {
      controls = ["2.14"], identifier = "IAM_POLICY_NO_STATEMENTS_WITH_ADMIN_ACCESS", global = true, parameters = {}
    }
    "ec2-instance-profile-attached" = {
      controls = ["2.16"], identifier = "EC2_INSTANCE_PROFILE_ATTACHED", global = false, parameters = {}
    }
    "s3-bucket-ssl-requests-only" = {
      controls = ["3.1.1"], identifier = "S3_BUCKET_SSL_REQUESTS_ONLY", global = false, parameters = {}
    }
    "s3-bucket-mfa-delete-enabled" = {
      controls = ["3.1.2"], identifier = "S3_BUCKET_MFA_DELETE_ENABLED", global = false, parameters = {}
    }
    "s3-bucket-level-public-access-prohibited" = {
      controls = ["3.1.4"], identifier = "S3_BUCKET_LEVEL_PUBLIC_ACCESS_PROHIBITED", global = false, parameters = {}
    }
    "rds-storage-encrypted" = {
      controls = ["3.2.1"], identifier = "RDS_STORAGE_ENCRYPTED", global = false, parameters = {}
    }
    "rds-automatic-minor-version-upgrade-enabled" = {
      controls = ["3.2.2"], identifier = "RDS_AUTOMATIC_MINOR_VERSION_UPGRADE_ENABLED", global = false, parameters = {}
    }
    "rds-instance-public-access-check" = {
      controls = ["3.2.3"], identifier = "RDS_INSTANCE_PUBLIC_ACCESS_CHECK", global = false, parameters = {}
    }
    "rds-multi-az-support" = {
      controls = ["3.2.4"], identifier = "RDS_MULTI_AZ_SUPPORT", global = false, parameters = {}
    }
    "rds-instance-deletion-protection-enabled" = {
      controls = ["3.2.5"], identifier = "RDS_INSTANCE_DELETION_PROTECTION_ENABLED", global = false, parameters = {}
    }
    "efs-encrypted-check" = {
      controls = ["3.3.1"], identifier = "EFS_ENCRYPTED_CHECK", global = false, parameters = {}
    }
    "cmk-backing-key-rotation-enabled" = {
      controls = ["4.6"], identifier = "CMK_BACKING_KEY_ROTATION_ENABLED", global = false, parameters = {}
    }
    "vpc-flow-logs-enabled" = {
      controls = ["4.7"], identifier = "VPC_FLOW_LOGS_ENABLED", global = false, parameters = {}
    }
    "ec2-ebs-encryption-by-default" = {
      controls = ["6.1.1"], identifier = "EC2_EBS_ENCRYPTION_BY_DEFAULT", global = false, parameters = {}
    }
    "restricted-common-ports" = {
      controls   = ["6.1.2", "6.3", "6.4"], identifier = "RESTRICTED_INCOMING_TRAFFIC", global = false
      parameters = { for i, port in local.restricted_ports : "blockedPort${i + 1}" => tostring(port) }
    }
    "nacl-no-unrestricted-ssh-rdp" = {
      controls = ["6.2"], identifier = "NACL_NO_UNRESTRICTED_SSH_RDP", global = false, parameters = {}
    }
    "vpc-default-security-group-closed" = {
      controls = ["6.5"], identifier = "VPC_DEFAULT_SECURITY_GROUP_CLOSED", global = false, parameters = {}
    }
    "ec2-imdsv2-check" = {
      controls = ["6.7"], identifier = "EC2_IMDSV2_CHECK", global = false, parameters = {}
    }
  }
}
