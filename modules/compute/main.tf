# -----------------------------------------------------------------------------
# Compute (EC2) controls from CIS section 6.
# -----------------------------------------------------------------------------

locals {
  owned_controls = ["6.1.1", "6.7"]
}

# 6.1.1 - EBS volume encryption by default, in every region
resource "aws_ebs_encryption_by_default" "this" {
  for_each = local.ctl["6.1.1"] ? toset(var.context.regions) : []

  region  = each.value
  enabled = true
}

resource "aws_ebs_default_kms_key" "this" {
  for_each = local.ctl["6.1.1"] ? { for region, arn in var.ebs_default_kms_key_arns : region => arn if contains(var.context.regions, region) } : {}

  region  = each.key
  key_arn = each.value
}

# 6.7 - new instances default to IMDSv2 only, in every region
resource "aws_ec2_instance_metadata_defaults" "this" {
  for_each = local.ctl["6.7"] ? toset(var.context.regions) : []

  region                      = each.value
  http_endpoint               = "enabled"
  http_tokens                 = "required"
  http_put_response_hop_limit = var.imds_hop_limit
}
