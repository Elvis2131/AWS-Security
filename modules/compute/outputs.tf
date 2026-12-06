output "ebs_encryption_regions" {
  description = "Regions in which EBS encryption by default is enforced."
  value       = sort(keys(aws_ebs_encryption_by_default.this))
}

output "imdsv2_regions" {
  description = "Regions in which new EC2 instances default to IMDSv2."
  value       = sort(keys(aws_ec2_instance_metadata_defaults.this))
}
