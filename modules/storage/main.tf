# -----------------------------------------------------------------------------
# CIS section 3 - Storage
# -----------------------------------------------------------------------------

locals {
  owned_controls = ["3.1.1", "3.1.3", "3.1.4", "3.1.5"]

  buckets = {
    for key, b in var.buckets : key => merge(b, {
      region = coalesce(b.region, var.context.home_region)
    })
  }
}

# 3.1.4 - account-level Block Public Access
resource "aws_s3_account_public_access_block" "this" {
  count = local.ctl["3.1.4"] ? 1 : 0

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 3.1.3 - discover and classify S3 data with Amazon Macie
resource "aws_macie2_account" "this" {
  for_each = local.ctl["3.1.3"] ? toset(var.context.regions) : []

  region                       = each.value
  finding_publishing_frequency = var.macie_finding_publishing_frequency
  status                       = "ENABLED"
}

# 3.1.1 / 3.1.4 / 3.1.5 - compliant buckets on request
module "bucket" {
  source   = "../s3-secure-bucket"
  for_each = local.buckets

  partition           = var.context.partition
  bucket_name         = "${var.context.name_prefix}-${each.key}-${var.context.account_id}-${each.value.region}"
  region              = each.value.region
  enforce_tls         = local.ctl["3.1.1"]
  block_public_access = local.ctl["3.1.4"]
  kms_key_arn         = local.ctl["3.1.5"] ? lookup(var.kms_key_arns, each.value.region, null) : null
  versioning_enabled  = each.value.versioning
  expiration_days     = each.value.expiration_days
  access_log_bucket   = var.access_log_bucket
  tags                = var.context.tags
}
