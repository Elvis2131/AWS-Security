# =============================================================================
# CIS Amazon Web Services Foundations Benchmark v7.1.0
#
# One module per service area. Each module is switched on or off with
# var.enabled_modules, and each control inside it with var.cis_profile_level
# and var.disabled_controls (delivered to the modules as local.context.controls).
# =============================================================================

module "iam" {
  source = "./modules/iam"
  count  = var.enabled_modules.iam ? 1 : 0

  context = local.context

  security_contact                = var.iam.security_contact
  password_minimum_length         = var.iam.password_minimum_length
  password_reuse_prevention       = var.iam.password_reuse_prevention
  password_max_age_days           = var.iam.password_max_age_days
  support_role_name               = var.iam.support_role_name
  support_role_trusted_principals = var.iam.support_role_trusted_principals
  access_analyzer_type            = var.iam.access_analyzer_type
}

module "organizations" {
  source = "./modules/organizations"
  count  = var.enabled_modules.organizations ? 1 : 0

  context = local.context

  centralized_root_features       = var.organizations.centralized_root_features
  guardrail_target_ids            = var.organizations.guardrail_target_ids
  guardrail_exempt_principal_arns = var.organizations.guardrail_exempt_principal_arns
  guardrail_allowed_regions       = var.organizations.guardrail_allowed_regions
  guardrail_deny_root_user        = var.organizations.guardrail_deny_root_user
  delegated_administrators        = var.organizations.delegated_administrators
}

module "logging" {
  source = "./modules/logging"
  count  = var.enabled_modules.logging ? 1 : 0

  context = local.context
  vpcs    = var.vpcs

  log_retention_days                = var.logging.log_retention_days
  s3_log_expiration_days            = var.logging.s3_log_expiration_days
  s3_log_transition_days            = var.logging.s3_log_transition_days
  s3_log_transition_storage_class   = var.logging.s3_log_transition_storage_class
  force_destroy_buckets             = var.logging.force_destroy_buckets
  is_organization_trail             = var.logging.is_organization_trail
  s3_data_event_bucket_arns         = var.logging.s3_data_event_bucket_arns
  bedrock_data_event_resource_types = var.logging.bedrock_data_event_resource_types
  config_snapshot_frequency         = var.logging.config_snapshot_frequency
  flow_log_traffic_type             = var.logging.flow_log_traffic_type
}

module "storage" {
  source = "./modules/storage"
  count  = var.enabled_modules.storage ? 1 : 0

  context = local.context

  macie_finding_publishing_frequency = var.storage.macie_finding_publishing_frequency
  buckets                            = var.storage.buckets
  kms_key_arns                       = local.kms_key_arns
  access_log_bucket                  = local.access_log_bucket
}

module "monitoring" {
  source = "./modules/monitoring"
  count  = var.enabled_modules.monitoring && local.monitoring_deployable ? 1 : 0

  context = local.context

  cloudtrail_log_group_name = coalesce(var.monitoring.cloudtrail_log_group_name, try(module.logging[0].cloudtrail_log_group_name, null))
  kms_key_arn               = lookup(local.kms_key_arns, var.home_region, null)
  alarm_subscriptions       = var.monitoring.alarm_subscriptions
  existing_sns_topic_arn    = var.monitoring.existing_sns_topic_arn
  metric_namespace          = var.monitoring.metric_namespace
  alarm_period_seconds      = var.monitoring.alarm_period_seconds
  alarm_thresholds          = var.monitoring.alarm_thresholds
  sso_in_use                = var.monitoring.sso_in_use
}

module "networking" {
  source = "./modules/networking"
  count  = var.enabled_modules.networking ? 1 : 0

  context = local.context
  vpcs    = var.vpcs

  gateway_endpoint_services = var.networking.gateway_endpoint_services
}

module "compute" {
  source = "./modules/compute"
  count  = var.enabled_modules.compute ? 1 : 0

  context = local.context

  imds_hop_limit           = var.compute.imds_hop_limit
  ebs_default_kms_key_arns = var.compute.ebs_default_kms_key_arns
}

module "security" {
  source = "./modules/security"
  count  = var.enabled_modules.security ? 1 : 0

  context = local.context

  config_rules_enabled                 = var.security.config_rules_enabled
  securityhub_standards                = var.security.securityhub_standards
  securityhub_enable_default_standards = var.security.securityhub_enable_default_standards
  max_unused_credential_days           = var.security.max_unused_credential_days
  max_access_key_age_days              = var.security.max_access_key_age_days
  additional_admin_ports               = var.security.additional_admin_ports

  # AWS Config rules need the configuration recorder (CIS 4.3) to exist first.
  depends_on = [module.logging]
}

module "machine_learning" {
  source = "./modules/machine_learning"
  count  = var.enabled_modules.machine_learning ? 1 : 0

  context = local.context
  vpcs    = var.vpcs

  kms_key_arns                    = local.kms_key_arns
  log_retention_days              = var.machine_learning.log_retention_days
  logged_modalities               = var.machine_learning.logged_modalities
  log_data_identifiers            = var.machine_learning.log_data_identifiers
  guardrail_filter_strengths      = var.machine_learning.guardrail_filter_strengths
  guardrail_blocked_message       = var.machine_learning.guardrail_blocked_message
  guardrail_pii_entities          = var.machine_learning.guardrail_pii_entities
  guardrail_grounding_threshold   = var.machine_learning.guardrail_grounding_threshold
  guardrail_relevance_threshold   = var.machine_learning.guardrail_relevance_threshold
  approved_model_arns             = var.machine_learning.approved_model_arns
  scp_target_ids                  = var.machine_learning.scp_target_ids
  endpoint_actions                = var.machine_learning.endpoint_actions
  endpoint_allowed_principal_arns = var.machine_learning.endpoint_allowed_principal_arns
}

# Cost governance. Not a CIS section: it has its own feature switches instead
# of control IDs.
module "finops" {
  source = "./modules/finops"
  count  = var.enabled_modules.finops ? 1 : 0

  context = local.context

  features                 = var.finops.features
  notification_emails      = var.finops.notification_emails
  monthly_budget_usd       = var.finops.monthly_budget_usd
  budget_alerts            = var.finops.budget_alerts
  service_budgets_usd      = var.finops.service_budgets_usd
  anomaly_threshold_usd    = var.finops.anomaly_threshold_usd
  anomaly_frequency        = var.finops.anomaly_frequency
  cost_allocation_tag_keys = var.finops.cost_allocation_tag_keys
}

# -----------------------------------------------------------------------------
# Guard rails on the configuration itself. Checks warn; they never block.
# -----------------------------------------------------------------------------

check "monitoring_has_a_trail" {
  assert {
    condition     = !var.enabled_modules.monitoring || local.monitoring_deployable
    error_message = "The monitoring module is enabled but has no CloudTrail log group: enable the logging module with control 4.1, or set monitoring.cloudtrail_log_group_name. No alarms were created."
  }
}

check "alarms_have_a_subscriber" {
  assert {
    condition     = !(var.enabled_modules.monitoring && local.monitoring_deployable) || var.monitoring.existing_sns_topic_arn != null || length(coalesce(var.monitoring.alarm_subscriptions, [])) > 0
    error_message = "Alarms are deployed but nobody is subscribed: set monitoring.alarm_subscriptions. CIS 5.x requires at least one active subscriber."
  }
}

check "security_contact_is_set" {
  assert {
    condition     = !(var.enabled_modules.iam && local.controls["2.3"]) || var.iam.security_contact != null
    error_message = "Control 2.3 is enabled but iam.security_contact is not set, so no security contact was registered."
  }
}
