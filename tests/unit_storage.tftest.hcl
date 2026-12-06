# Unit tests: modules/s3-secure-bucket and modules/storage (CIS 3.1.1, 3.1.3, 3.1.4, 3.1.5)

mock_provider "aws" {
  source = "./tests/mocks"
}

variables {
  context = {
    account_id  = "123456789012"
    home_region = "eu-west-1"
    regions     = ["eu-west-1", "us-east-1"]
  }
}

run "secure_bucket_defaults" {
  module {
    source = "./modules/s3-secure-bucket"
  }

  variables {
    bucket_name       = "cis-test-123456789012-eu-west-1"
    region            = "eu-west-1"
    access_log_bucket = "cis-access-logs"
  }

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.this[0].block_public_acls,
      aws_s3_bucket_public_access_block.this[0].block_public_policy,
      aws_s3_bucket_public_access_block.this[0].ignore_public_acls,
      aws_s3_bucket_public_access_block.this[0].restrict_public_buckets,
    ])
    error_message = "CIS 3.1.4: all four Block Public Access settings must be on."
  }

  assert {
    condition = anytrue([
      for s in jsondecode(aws_s3_bucket_policy.this[0].policy).Statement :
      s.Effect == "Deny" && s.Action == "s3:*" && try(s.Condition.Bool["aws:SecureTransport"], "") == "false"
    ])
    error_message = "CIS 3.1.1: the bucket policy must deny requests that are not sent over TLS."
  }

  assert {
    condition = anytrue([
      for s in jsondecode(aws_s3_bucket_policy.this[0].policy).Statement :
      s.Effect == "Deny" && try(s.Condition.NumericLessThan["s3:TlsVersion"], "") == "1.2"
    ])
    error_message = "CIS 3.1.1: the bucket policy must deny TLS versions below 1.2."
  }

  assert {
    condition     = one(one(aws_s3_bucket_server_side_encryption_configuration.this.rule).apply_server_side_encryption_by_default).sse_algorithm == "AES256"
    error_message = "CIS 3.1.5: default encryption must be declared explicitly (SSE-S3 without a key)."
  }

  assert {
    condition     = aws_s3_bucket_logging.this[0].target_bucket == "cis-access-logs"
    error_message = "CIS 4.4: server access logging must target the supplied bucket."
  }

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Enabled"
    error_message = "Versioning must be enabled by default."
  }
}

run "secure_bucket_uses_kms_when_a_key_is_given" {
  module {
    source = "./modules/s3-secure-bucket"
  }

  variables {
    bucket_name = "cis-test-123456789012-eu-west-1"
    region      = "eu-west-1"
    kms_key_arn = "arn:aws:kms:eu-west-1:123456789012:key/11111111-2222-3333-4444-555555555555"
  }

  assert {
    condition     = one(one(aws_s3_bucket_server_side_encryption_configuration.this.rule).apply_server_side_encryption_by_default).sse_algorithm == "aws:kms"
    error_message = "CIS 3.1.5: a supplied CMK must switch default encryption to SSE-KMS."
  }

  assert {
    condition     = length(aws_s3_bucket_logging.this) == 0
    error_message = "Access logging must stay off when no target bucket is given."
  }
}

run "secure_bucket_appends_caller_statements" {
  module {
    source = "./modules/s3-secure-bucket"
  }

  variables {
    bucket_name = "cis-test-123456789012-eu-west-1"
    region      = "eu-west-1"
    policy_statements = [{
      Sid       = "Extra"
      Effect    = "Allow"
      Principal = { Service = "cloudtrail.amazonaws.com" }
      Action    = "s3:GetBucketAcl"
      Resource  = "arn:aws:s3:::cis-test-123456789012-eu-west-1"
    }]
  }

  assert {
    condition     = [for s in jsondecode(aws_s3_bucket_policy.this[0].policy).Statement : s.Sid] == ["DenyInsecureTransport", "DenyOutdatedTls", "Extra"]
    error_message = "Caller statements must be appended after the TLS statements."
  }
}

run "secure_bucket_rejects_invalid_names" {
  command = plan

  module {
    source = "./modules/s3-secure-bucket"
  }

  variables {
    bucket_name = "Invalid_Bucket"
    region      = "eu-west-1"
  }

  expect_failures = [var.bucket_name]
}

run "storage_defaults" {
  module {
    source = "./modules/storage"
  }

  variables {
    buckets = { data = {} }
  }

  assert {
    condition = alltrue([
      aws_s3_account_public_access_block.this[0].block_public_acls,
      aws_s3_account_public_access_block.this[0].block_public_policy,
      aws_s3_account_public_access_block.this[0].ignore_public_acls,
      aws_s3_account_public_access_block.this[0].restrict_public_buckets,
    ])
    error_message = "CIS 3.1.4: account-level Block Public Access must be fully enabled."
  }

  assert {
    condition     = output.macie_regions == tolist(["eu-west-1", "us-east-1"])
    error_message = "CIS 3.1.3: Macie must be enabled in every configured region."
  }

  assert {
    condition     = output.bucket_names["data"] == "cis-data-123456789012-eu-west-1"
    error_message = "Requested buckets must follow the naming convention and default to the home region."
  }
}

run "storage_controls_can_be_switched_off" {
  module {
    source = "./modules/storage"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "3.1.3" = false, "3.1.4" = false }
    }
  }

  assert {
    condition     = !output.account_public_access_blocked && length(output.macie_regions) == 0
    error_message = "Controls 3.1.3 and 3.1.4 must deploy nothing when switched off."
  }
}

run "storage_rejects_unknown_macie_frequency" {
  command = plan

  module {
    source = "./modules/storage"
  }

  variables {
    macie_finding_publishing_frequency = "DAILY"
  }

  expect_failures = [var.macie_finding_publishing_frequency]
}
