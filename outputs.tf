# =============================================================================
# Compliance view
# =============================================================================

output "control_status" {
  description = "Every benchmark control with its status in this deployment: enforced, detected, manual, disabled, out-of-profile or module-disabled."
  value       = local.control_status
}

output "compliance_summary" {
  description = "Number of controls per status."
  value = {
    for status in distinct([for c in values(local.control_status) : c.status]) :
    status => length([for c in values(local.control_status) : c if c.status == status])
  }
}

output "manual_controls" {
  description = "Controls that Terraform cannot implement and that need a documented process (see docs/CONTROLS.md)."
  value       = { for id, c in local.control_status : id => c.title if c.status == "manual" }
}

# =============================================================================
# Resources other stacks commonly need
# =============================================================================

output "kms_key_arns" {
  description = "Map of region => ARN of the audit-log CMK."
  value       = local.kms_key_arns
}

output "cloudtrail_arn" {
  description = "ARN of the multi-region CloudTrail trail."
  value       = try(module.logging[0].cloudtrail_arn, null)
}

output "cloudtrail_log_group_name" {
  description = "CloudWatch log group receiving CloudTrail events."
  value       = try(module.logging[0].cloudtrail_log_group_name, null)
}

output "audit_bucket_names" {
  description = "Names of the audit buckets (CloudTrail, AWS Config, S3 access logs)."
  value = {
    cloudtrail  = try(module.logging[0].cloudtrail_bucket_name, null)
    config      = try(module.logging[0].config_bucket_name, null)
    access_logs = local.access_log_bucket
  }
}

output "flow_log_ids" {
  description = "Map of VPC name => flow log ID."
  value       = try(module.logging[0].flow_log_ids, {})
}

output "alarm_sns_topic_arn" {
  description = "SNS topic receiving the CIS section 5 alarms."
  value       = try(module.monitoring[0].sns_topic_arn, null)
}

output "alarm_arns" {
  description = "Map of CIS control ID => CloudWatch alarm ARN."
  value       = try(module.monitoring[0].alarm_arns, {})
}

output "support_role_arn" {
  description = "ARN of the AWS Support role (CIS 2.15)."
  value       = try(module.iam[0].support_role_arn, null)
}

output "access_analyzer_arns" {
  description = "Map of region => IAM External Access Analyzer ARN."
  value       = try(module.iam[0].access_analyzer_arns, {})
}

output "storage_bucket_names" {
  description = "Map of bucket key => name for the buckets requested through storage.buckets."
  value       = try(module.storage[0].bucket_names, {})
}

output "config_rule_names" {
  description = "Map of \"<region>/<rule>\" => AWS Config rule name."
  value       = try(module.security[0].config_rule_names, {})
}

output "securityhub_regions" {
  description = "Regions in which AWS Security Hub is enabled."
  value       = try(module.security[0].securityhub_regions, [])
}

output "bedrock_guardrails" {
  description = "Map of region => baseline Bedrock guardrail ARN and version, for workloads to attach."
  value       = try(module.machine_learning[0].guardrails, {})
}

output "bedrock_invocation_log_group_names" {
  description = "Map of region => Bedrock model invocation log group."
  value       = try(module.machine_learning[0].invocation_log_group_names, {})
}

# =============================================================================
# FinOps
# =============================================================================

output "budget_names" {
  description = "Names of the AWS Budgets managed by the finops module."
  value       = try(module.finops[0].budget_names, [])
}

output "cost_anomaly_monitor_arn" {
  description = "ARN of the Cost Anomaly Detection monitor."
  value       = try(module.finops[0].anomaly_monitor_arn, null)
}

output "finops_features" {
  description = "FinOps features and whether each one is deployed."
  value       = try(module.finops[0].features, {})
}
