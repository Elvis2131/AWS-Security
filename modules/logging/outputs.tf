output "kms_key_arns" {
  description = "Map of region => ARN of the audit-log CMK (empty when control 4.5 is off)."
  value       = { for region, key in aws_kms_key.this : region => key.arn }
}

output "cloudtrail_arn" {
  description = "ARN of the multi-region trail (null when control 4.1 is off)."
  value       = one(aws_cloudtrail.this[*].arn)
}

output "cloudtrail_log_group_name" {
  description = "CloudWatch log group receiving CloudTrail events; input for the monitoring module (null when control 4.1 is off)."
  value       = one(aws_cloudwatch_log_group.cloudtrail[*].name)
}

output "cloudtrail_bucket_name" {
  description = "Bucket storing CloudTrail logs (null when control 4.1 is off)."
  value       = one(module.cloudtrail_bucket[*].name)
}

output "access_log_bucket_name" {
  description = "Bucket receiving S3 server access logs (null when control 4.4 is off)."
  value       = local.access_log_bucket_name
  depends_on  = [module.access_log_bucket]
}

output "config_bucket_name" {
  description = "Bucket storing AWS Config snapshots and history (null when control 4.3 is off)."
  value       = one(module.config_bucket[*].name)
}

output "config_recorder_regions" {
  description = "Regions in which the AWS Config recorder is enabled."
  value       = sort(keys(aws_config_configuration_recorder_status.this))
}

output "flow_log_ids" {
  description = "Map of VPC name => flow log ID."
  value       = { for name, fl in aws_flow_log.this : name => fl.id }
}
