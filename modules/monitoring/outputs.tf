output "sns_topic_arn" {
  description = "SNS topic that receives every benchmark alarm."
  value       = local.topic_arn
}

output "alarm_arns" {
  description = "Map of CIS control ID => CloudWatch alarm ARN."
  value       = { for id, alarm in aws_cloudwatch_metric_alarm.this : id => alarm.arn }
}

output "metric_filter_patterns" {
  description = "Map of CIS control ID => metric filter pattern in use."
  value       = { for id, filter in aws_cloudwatch_log_metric_filter.this : id => filter.pattern }
}
