# 4.1 multi-region trail      4.2 log file validation   4.5 SSE-KMS
# 4.8 / 4.9 S3 data events    7.4.1 Bedrock data events

locals {
  trail_enabled = local.ctl["4.1"]

  cloudtrail_bucket_name = "${local.prefix}-cloudtrail-${local.bucket_suffix}"
  cloudtrail_bucket_arn  = "arn:${local.partition}:s3:::${local.cloudtrail_bucket_name}"

  s3_write = local.ctl["4.8"]
  s3_read  = local.ctl["4.9"]

  # One advanced event selector per entry. `read_only` is null when both
  # reads and writes are recorded.
  event_selectors = concat(
    [{
      name          = "Management events"
      resource_type = null
      read_only     = null
      arn_prefixes  = []
    }],
    local.s3_write || local.s3_read ? [{
      name          = "S3 object-level events"
      resource_type = "AWS::S3::Object"
      read_only     = local.s3_write && local.s3_read ? null : tostring(local.s3_read)
      arn_prefixes  = [for arn in var.s3_data_event_bucket_arns : "${arn}/"]
    }] : [],
    local.ctl["7.4.1"] ? [for type in var.bedrock_data_event_resource_types : {
      name          = "Bedrock data events ${type}"
      resource_type = type
      read_only     = null
      arn_prefixes  = []
    }] : [],
  )
}

module "cloudtrail_bucket" {
  source = "../s3-secure-bucket"
  count  = local.trail_enabled ? 1 : 0

  partition                = var.context.partition
  bucket_name              = local.cloudtrail_bucket_name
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
      Sid       = "AWSCloudTrailAclCheck"
      Effect    = "Allow"
      Principal = { Service = "cloudtrail.amazonaws.com" }
      Action    = "s3:GetBucketAcl"
      Resource  = local.cloudtrail_bucket_arn
      Condition = { StringEquals = { "aws:SourceArn" = local.trail_arn } }
    },
    {
      Sid       = "AWSCloudTrailWrite"
      Effect    = "Allow"
      Principal = { Service = "cloudtrail.amazonaws.com" }
      Action    = "s3:PutObject"
      Resource  = "${local.cloudtrail_bucket_arn}/AWSLogs/*"
      Condition = {
        StringEquals = {
          "aws:SourceArn" = local.trail_arn
          "s3:x-amz-acl"  = "bucket-owner-full-control"
        }
      }
    },
  ]

  # The access-log bucket must exist before logging is pointed at it.
  depends_on = [module.access_log_bucket]
}

# CloudWatch Logs delivery: required by the section 5 metric filters.
resource "aws_cloudwatch_log_group" "cloudtrail" {
  count = local.trail_enabled ? 1 : 0

  region            = local.home_region
  name              = "/aws/cloudtrail/${local.trail_name}"
  retention_in_days = var.log_retention_days
  kms_key_id        = local.home_kms_arn
  tags              = var.context.tags
}

resource "aws_iam_role" "cloudtrail" {
  count = local.trail_enabled ? 1 : 0

  name = "${local.prefix}-cloudtrail-to-cloudwatch"
  tags = var.context.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "cloudtrail.amazonaws.com" }
      Condition = { StringEquals = { "aws:SourceArn" = local.trail_arn } }
    }]
  })
}

resource "aws_iam_role_policy" "cloudtrail" {
  count = local.trail_enabled ? 1 : 0

  name = "write-cloudwatch-logs"
  role = aws_iam_role.cloudtrail[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
      Resource = "${aws_cloudwatch_log_group.cloudtrail[0].arn}:log-stream:*"
    }]
  })
}

resource "aws_cloudtrail" "this" {
  count = local.trail_enabled ? 1 : 0

  region                        = local.home_region
  name                          = local.trail_name
  s3_bucket_name                = module.cloudtrail_bucket[0].name
  is_multi_region_trail         = true
  include_global_service_events = true
  is_organization_trail         = var.is_organization_trail
  enable_logging                = true
  enable_log_file_validation    = local.ctl["4.2"]
  kms_key_id                    = local.home_kms_arn
  cloud_watch_logs_group_arn    = "${aws_cloudwatch_log_group.cloudtrail[0].arn}:*"
  cloud_watch_logs_role_arn     = aws_iam_role.cloudtrail[0].arn
  tags                          = var.context.tags

  dynamic "advanced_event_selector" {
    for_each = local.event_selectors
    iterator = selector

    content {
      name = selector.value.name

      field_selector {
        field  = "eventCategory"
        equals = [selector.value.resource_type == null ? "Management" : "Data"]
      }

      dynamic "field_selector" {
        for_each = selector.value.resource_type == null ? [] : [selector.value.resource_type]
        content {
          field  = "resources.type"
          equals = [field_selector.value]
        }
      }

      dynamic "field_selector" {
        for_each = selector.value.read_only == null ? [] : [selector.value.read_only]
        content {
          field  = "readOnly"
          equals = [field_selector.value]
        }
      }

      dynamic "field_selector" {
        for_each = length(selector.value.arn_prefixes) > 0 ? [selector.value.arn_prefixes] : []
        content {
          field       = "resources.ARN"
          starts_with = field_selector.value
        }
      }
    }
  }

  depends_on = [aws_iam_role_policy.cloudtrail]
}
