output "password_policy" {
  description = "Effective IAM password policy settings (null when controls 2.8 and 2.9 are both off)."
  value = one([for p in aws_iam_account_password_policy.this : {
    minimum_password_length   = p.minimum_password_length
    password_reuse_prevention = p.password_reuse_prevention
  }])
}

output "support_role_arn" {
  description = "ARN of the AWS Support role (null when control 2.15 is off)."
  value       = one(aws_iam_role.support[*].arn)
}

output "access_analyzer_arns" {
  description = "Map of region => IAM External Access Analyzer ARN."
  value       = { for region, a in aws_accessanalyzer_analyzer.this : region => a.arn }
}
