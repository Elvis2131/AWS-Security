# -----------------------------------------------------------------------------
# CIS section 4 - Logging
#   kms.tf        4.5, 4.6   customer-managed keys
#   cloudtrail.tf 4.1, 4.2, 4.4, 4.8, 4.9, 7.4.1
#   config.tf     4.3
#   flow_logs.tf  4.7
# -----------------------------------------------------------------------------

locals {
  owned_controls = ["4.1", "4.2", "4.3", "4.4", "4.5", "4.6", "4.7", "4.8", "4.9", "7.4.1"]

  prefix      = var.context.name_prefix
  account_id  = var.context.account_id
  partition   = var.context.partition
  home_region = var.context.home_region

  bucket_suffix = "${local.account_id}-${local.home_region}"

  # Names are built from inputs (not read back from resources) so that
  # everything derived from them is known at plan time.
  access_log_bucket_name = local.ctl["4.4"] ? "${local.prefix}-access-logs-${local.bucket_suffix}" : null
  home_kms_arn           = try(aws_kms_key.this[local.home_region].arn, null)

  # Settings shared by every audit bucket.
  audit_bucket_defaults = {
    region            = local.home_region
    kms_key_arn       = local.home_kms_arn
    access_log_bucket = local.access_log_bucket_name
    expiration_days   = var.s3_log_expiration_days
    transition_days   = var.s3_log_transition_days
    transition_class  = var.s3_log_transition_storage_class
    force_destroy     = var.force_destroy_buckets
    tags              = var.context.tags
  }
}

# 4.4 - target bucket for S3 server access logs
module "access_log_bucket" {
  source = "../s3-secure-bucket"
  count  = local.ctl["4.4"] ? 1 : 0

  partition                = var.context.partition
  bucket_name              = local.access_log_bucket_name
  region                   = local.home_region
  expiration_days          = var.s3_log_expiration_days
  transition_days          = var.s3_log_transition_days
  transition_storage_class = var.s3_log_transition_storage_class
  force_destroy            = var.force_destroy_buckets
  tags                     = var.context.tags

  # Access-log target buckets only support SSE-S3, so no KMS key is set.
  policy_statements = [{
    Sid       = "AllowS3ServerAccessLogs"
    Effect    = "Allow"
    Principal = { Service = "logging.s3.amazonaws.com" }
    Action    = "s3:PutObject"
    Resource  = "arn:${local.partition}:s3:::${local.access_log_bucket_name}/*"
    Condition = { StringEquals = { "aws:SourceAccount" = local.account_id } }
  }]
}
