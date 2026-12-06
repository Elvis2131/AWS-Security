# =============================================================================
# Feature toggles
# =============================================================================

variable "cis_profile_level" {
  description = "CIS profile to apply. 1 = essential controls only, 2 = Level 1 plus defence-in-depth controls."
  type        = number
  default     = 2
  nullable    = false

  validation {
    condition     = contains([1, 2], var.cis_profile_level)
    error_message = "cis_profile_level must be 1 or 2."
  }
}

variable "enabled_modules" {
  description = <<-EOT
    Switch whole service modules on or off.

    organizations, machine_learning and finops are off by default: the first
    must run in the AWS Organizations management account, the second only
    matters for accounts that use Amazon Bedrock, and the third (cost
    governance, not part of the benchmark) needs a budget and recipients.
  EOT

  type = object({
    iam              = optional(bool, true)
    organizations    = optional(bool, false)
    storage          = optional(bool, true)
    logging          = optional(bool, true)
    monitoring       = optional(bool, true)
    networking       = optional(bool, true)
    compute          = optional(bool, true)
    security         = optional(bool, true)
    machine_learning = optional(bool, false)
    finops           = optional(bool, false)
  })
  default  = {}
  nullable = false
}

variable "disabled_controls" {
  description = "CIS control IDs to switch off individually, e.g. [\"4.3\", \"5.1\"]. See docs/CONTROLS.md for every ID."
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for id in var.disabled_controls : contains(keys(local.catalog), id)])
    error_message = "disabled_controls contains an ID that is not in controls.yaml (CIS AWS Foundations Benchmark v7.1.0)."
  }

  validation {
    condition     = alltrue([for id in var.disabled_controls : local.catalog[id].implementation != "manual" if contains(keys(local.catalog), id)])
    error_message = "disabled_controls contains a manual control. Manual controls deploy nothing, so there is nothing to switch off."
  }
}

# =============================================================================
# Deployment context
# =============================================================================

variable "name_prefix" {
  description = "Prefix for every resource name."
  type        = string
  default     = "cis"
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,19}$", var.name_prefix))
    error_message = "name_prefix must be 2-20 characters: lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "home_region" {
  description = "Region hosting singleton resources: the CloudTrail trail, audit buckets, alarms and SNS topic."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.home_region))
    error_message = "home_region must be a valid AWS region name, e.g. eu-west-1."
  }
}

variable "regions" {
  description = "Every region in which regional controls are applied (must include home_region). Defaults to home_region only. List every region enabled in the account to meet the benchmark's \"all regions\" controls."
  type        = list(string)
  default     = null

  validation {
    condition     = var.regions == null || contains(coalesce(var.regions, []), var.home_region)
    error_message = "regions must include home_region."
  }
}

variable "tags" {
  description = "Tags applied to every taggable resource."
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition     = alltrue([for k in keys(var.tags) : !startswith(lower(k), "aws:")])
    error_message = "Tag keys must not start with the reserved prefix aws:."
  }
}

variable "vpcs" {
  description = <<-EOT
    VPCs that receive per-VPC controls, keyed by a short stable name:
    flow logs (4.7), default security group lockdown (6.5), gateway endpoints
    (6.8, needs route_table_ids) and Bedrock interface endpoints (7.5.1, needs
    subnet_ids and cidr_blocks). Validation rules live in modules/_shared/vpcs.tf.
  EOT

  type = map(object({
    vpc_id          = string
    region          = string
    cidr_blocks     = optional(list(string), [])
    subnet_ids      = optional(list(string), [])
    route_table_ids = optional(list(string), [])
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for v in values(var.vpcs) : can(regex("^vpc-[0-9a-f]{8,17}$", v.vpc_id))])
    error_message = "Every vpcs[*].vpc_id must look like vpc-0123456789abcdef0."
  }
}

# =============================================================================
# Module settings
#
# Every attribute is optional. An omitted attribute falls back to the default
# declared (and validated) on the variable of the same name inside the module,
# so defaults and validation rules exist in one place only. See each module's
# README for the full description of every setting.
# =============================================================================

variable "iam" {
  description = "Settings for modules/iam (CIS 2.x)."
  type = object({
    security_contact = optional(object({
      name  = string
      title = string
      email = string
      phone = string
    }))
    password_minimum_length         = optional(number)
    password_reuse_prevention       = optional(number)
    password_max_age_days           = optional(number)
    support_role_name               = optional(string)
    support_role_trusted_principals = optional(list(string))
    access_analyzer_type            = optional(string)
  })
  default  = {}
  nullable = false
}

variable "organizations" {
  description = "Settings for modules/organizations (CIS 2.1.x). Only used when enabled_modules.organizations is true."
  type = object({
    centralized_root_features       = optional(list(string))
    guardrail_target_ids            = optional(list(string))
    guardrail_exempt_principal_arns = optional(list(string))
    guardrail_allowed_regions       = optional(list(string))
    guardrail_deny_root_user        = optional(bool)
    delegated_administrators        = optional(map(string))
  })
  default  = {}
  nullable = false
}

variable "storage" {
  description = "Settings for modules/storage (CIS 3.x)."
  type = object({
    macie_finding_publishing_frequency = optional(string)
    buckets = optional(map(object({
      region          = optional(string)
      versioning      = optional(bool, true)
      expiration_days = optional(number, 0)
    })))
  })
  default  = {}
  nullable = false
}

variable "logging" {
  description = "Settings for modules/logging (CIS 4.x and 7.4.1)."
  type = object({
    log_retention_days                = optional(number)
    s3_log_expiration_days            = optional(number)
    s3_log_transition_days            = optional(number)
    s3_log_transition_storage_class   = optional(string)
    force_destroy_buckets             = optional(bool)
    is_organization_trail             = optional(bool)
    s3_data_event_bucket_arns         = optional(list(string))
    bedrock_data_event_resource_types = optional(list(string))
    config_snapshot_frequency         = optional(string)
    flow_log_traffic_type             = optional(string)
  })
  default  = {}
  nullable = false
}

variable "monitoring" {
  description = "Settings for modules/monitoring (CIS 5.1-5.15). Set cloudtrail_log_group_name to monitor a trail that is not managed here."
  type = object({
    cloudtrail_log_group_name = optional(string)
    alarm_subscriptions = optional(list(object({
      protocol = string
      endpoint = string
    })))
    existing_sns_topic_arn = optional(string)
    metric_namespace       = optional(string)
    alarm_period_seconds   = optional(number)
    alarm_thresholds       = optional(map(number))
    sso_in_use             = optional(bool)
  })
  default  = {}
  nullable = false
}

variable "networking" {
  description = "Settings for modules/networking (CIS 6.5, 6.8)."
  type = object({
    gateway_endpoint_services = optional(list(string))
  })
  default  = {}
  nullable = false
}

variable "compute" {
  description = "Settings for modules/compute (CIS 6.1.1, 6.7)."
  type = object({
    imds_hop_limit           = optional(number)
    ebs_default_kms_key_arns = optional(map(string))
  })
  default  = {}
  nullable = false
}

variable "security" {
  description = "Settings for modules/security (CIS 5.16 and the AWS Config detective rules)."
  type = object({
    config_rules_enabled                 = optional(bool)
    securityhub_standards                = optional(list(string))
    securityhub_enable_default_standards = optional(bool)
    max_unused_credential_days           = optional(number)
    max_access_key_age_days              = optional(number)
    additional_admin_ports               = optional(list(number))
  })
  default  = {}
  nullable = false
}

variable "machine_learning" {
  description = "Settings for modules/machine_learning (CIS 7.x, Amazon Bedrock). Only used when enabled_modules.machine_learning is true."
  type = object({
    log_retention_days = optional(number)
    logged_modalities = optional(object({
      text      = optional(bool, true)
      image     = optional(bool, true)
      embedding = optional(bool, true)
      video     = optional(bool, true)
    }))
    log_data_identifiers            = optional(list(string))
    guardrail_filter_strengths      = optional(map(string))
    guardrail_blocked_message       = optional(string)
    guardrail_pii_entities          = optional(map(string))
    guardrail_grounding_threshold   = optional(number)
    guardrail_relevance_threshold   = optional(number)
    approved_model_arns             = optional(list(string))
    scp_target_ids                  = optional(list(string))
    endpoint_actions                = optional(map(list(string)))
    endpoint_allowed_principal_arns = optional(list(string))
  })
  default  = {}
  nullable = false
}

variable "finops" {
  description = "Settings for modules/finops (cost governance; not part of the CIS benchmark). Only used when enabled_modules.finops is true."
  type = object({
    features = optional(object({
      budgets              = optional(bool, true)
      anomaly_detection    = optional(bool, true)
      compute_optimizer    = optional(bool, true)
      cost_allocation_tags = optional(bool, true)
    }))
    notification_emails = optional(list(string))
    monthly_budget_usd  = optional(number)
    budget_alerts = optional(list(object({
      threshold_percent = number
      type              = string
    })))
    service_budgets_usd      = optional(map(number))
    anomaly_threshold_usd    = optional(number)
    anomaly_frequency        = optional(string)
    cost_allocation_tag_keys = optional(list(string))
  })
  default  = {}
  nullable = false
}
