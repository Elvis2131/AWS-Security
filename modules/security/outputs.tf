output "config_rule_names" {
  description = "Map of \"<region>/<rule>\" => deployed AWS Config rule name."
  value       = { for key, rule in aws_config_config_rule.this : key => rule.name }
}

output "detected_controls" {
  description = "CIS control IDs that currently have at least one AWS Config rule deployed."
  value       = sort(distinct(flatten([for rule in values(local.enabled_rules) : [for id in rule.controls : id if local.ctl[id]]])))
}

output "securityhub_regions" {
  description = "Regions in which AWS Security Hub is enabled."
  value       = sort(keys(aws_securityhub_account.this))
}

output "securityhub_standard_arns" {
  description = "Security Hub standards subscribed to, across all regions."
  value       = sort([for s in aws_securityhub_standards_subscription.this : s.standards_arn])
}
