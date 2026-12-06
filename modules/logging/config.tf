# 4.3 - AWS Config in every region

locals {
  config_enabled     = local.ctl["4.3"]
  config_regions     = local.config_enabled ? toset(var.context.regions) : toset([])
  config_bucket_name = "${local.prefix}-config-${local.bucket_suffix}"
  config_bucket_arn  = "arn:${local.partition}:s3:::${local.config_bucket_name}"
}

module "config_bucket" {
  source = "../s3-secure-bucket"
  count  = local.config_enabled ? 1 : 0

  partition                = var.context.partition
  bucket_name              = local.config_bucket_name
  region                   = local.audit_bucket_defaults.region
  kms_key_arn              = local.audit_bucket_defaults.kms_key_arn
  access_log_bucket        = local.audit_bucket_defaults.access_log_bucket
  expiration_days          = local.audit_bucket_defaults.expiration_days
  transition_days          = local.audit_bucket_defaults.transition_days
  transition_storage_class = local.audit_bucket_defaults.transition_class
  force_destroy            = local.audit_bucket_defaults.force_destroy
  tags                     = local.audit_bucket_defaults.tags

  policy_statements = [
    {
      Sid       = "AWSConfigBucketPermissionsCheck"
      Effect    = "Allow"
      Principal = { Service = "config.amazonaws.com" }
      Action    = ["s3:GetBucketAcl", "s3:ListBucket"]
      Resource  = local.config_bucket_arn
      Condition = { StringEquals = { "aws:SourceAccount" = local.account_id } }
    },
    {
      Sid       = "AWSConfigBucketDelivery"
      Effect    = "Allow"
      Principal = { Service = "config.amazonaws.com" }
      Action    = "s3:PutObject"
      Resource  = "${local.config_bucket_arn}/AWSLogs/${local.account_id}/Config/*"
      Condition = {
        StringEquals = {
          "aws:SourceAccount" = local.account_id
          "s3:x-amz-acl"      = "bucket-owner-full-control"
        }
      }
    },
  ]

  # The access-log bucket must exist before logging is pointed at it.
  depends_on = [module.access_log_bucket]
}

resource "aws_iam_role" "config" {
  count = local.config_enabled ? 1 : 0

  name = "${local.prefix}-config-recorder"
  tags = var.context.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "config.amazonaws.com" }
      Condition = { StringEquals = { "aws:SourceAccount" = local.account_id } }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "config" {
  count = local.config_enabled ? 1 : 0

  role       = aws_iam_role.config[0].name
  policy_arn = "arn:${local.partition}:iam::aws:policy/service-role/AWS_ConfigRole"
}

resource "aws_iam_role_policy" "config_delivery" {
  count = local.config_enabled ? 1 : 0

  name = "deliver-to-s3"
  role = aws_iam_role.config[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect   = "Allow"
          Action   = "s3:GetBucketAcl"
          Resource = local.config_bucket_arn
        },
        {
          Effect    = "Allow"
          Action    = "s3:PutObject"
          Resource  = "${local.config_bucket_arn}/AWSLogs/${local.account_id}/Config/*"
          Condition = { StringEquals = { "s3:x-amz-acl" = "bucket-owner-full-control" } }
        },
      ],
      local.home_kms_arn != null ? [{
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:GenerateDataKey*"]
        Resource = local.home_kms_arn
      }] : [],
    )
  })
}

resource "aws_config_configuration_recorder" "this" {
  for_each = local.config_regions

  region   = each.value
  name     = "${local.prefix}-recorder"
  role_arn = aws_iam_role.config[0].arn

  recording_group {
    all_supported = true
    # Global resources (IAM) are recorded once, in the home region.
    include_global_resource_types = each.value == local.home_region
  }
}

resource "aws_config_delivery_channel" "this" {
  for_each = local.config_regions

  region         = each.value
  name           = "${local.prefix}-delivery"
  s3_bucket_name = module.config_bucket[0].name

  snapshot_delivery_properties {
    delivery_frequency = var.config_snapshot_frequency
  }

  depends_on = [aws_config_configuration_recorder.this, aws_iam_role_policy.config_delivery]
}

resource "aws_config_configuration_recorder_status" "this" {
  for_each = local.config_regions

  region     = each.value
  name       = aws_config_configuration_recorder.this[each.value].name
  is_enabled = true

  depends_on = [aws_config_delivery_channel.this]
}
