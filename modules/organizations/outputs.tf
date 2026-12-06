output "guardrail_policy_id" {
  description = "ID of the baseline guardrail SCP (null when control 2.1.2 is off)."
  value       = one(aws_organizations_policy.guardrail[*].id)
}

output "guardrail_policy_json" {
  description = "Rendered guardrail SCP document (null when control 2.1.2 is off)."
  value       = one(aws_organizations_policy.guardrail[*].content)
}

output "delegated_administrators" {
  description = "Map of service principal => delegated administrator account ID registered by this module."
  value       = { for service, d in aws_organizations_delegated_administrator.this : service => d.account_id }
}
