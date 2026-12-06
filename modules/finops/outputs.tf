output "budget_names" {
  description = "Names of the AWS Budgets created by this module."
  value       = sort([for b in aws_budgets_budget.this : b.name])
}

output "anomaly_monitor_arn" {
  description = "ARN of the Cost Anomaly Detection monitor (null when the feature is off)."
  value       = one(aws_ce_anomaly_monitor.services[*].arn)
}

output "cost_allocation_tag_keys" {
  description = "Tag keys activated as cost allocation tags."
  value       = sort(keys(aws_ce_cost_allocation_tag.this))
}

output "features" {
  description = "FinOps features and whether each one is deployed."
  value = {
    budgets              = length(aws_budgets_budget.this) > 0
    anomaly_detection    = length(aws_ce_anomaly_monitor.services) > 0
    compute_optimizer    = length(aws_computeoptimizer_enrollment_status.this) > 0
    cost_allocation_tags = length(aws_ce_cost_allocation_tag.this) > 0
  }
}
