output "name" {
  description = "Bucket name."
  value       = aws_s3_bucket.this.bucket
}

output "arn" {
  description = "Bucket ARN."
  value       = aws_s3_bucket.this.arn
}

output "policy_json" {
  description = "Rendered bucket policy (null when the bucket has no policy)."
  value       = one(aws_s3_bucket_policy.this[*].policy)
}
