output "account_public_access_blocked" {
  description = "True when account-level S3 Block Public Access is managed by this module."
  value       = length(aws_s3_account_public_access_block.this) > 0
}

output "macie_regions" {
  description = "Regions in which Amazon Macie is enabled."
  value       = sort(keys(aws_macie2_account.this))
}

output "bucket_names" {
  description = "Map of bucket key => bucket name."
  value       = { for key, b in module.bucket : key => b.name }
}

output "bucket_arns" {
  description = "Map of bucket key => bucket ARN."
  value       = { for key, b in module.bucket : key => b.arn }
}
