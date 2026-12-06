# Unit tests: modules/logging (CIS 4.1-4.9, 7.4.1)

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

run "defaults_meet_the_benchmark" {
  module {
    source = "./modules/logging"
  }

  variables {
    vpcs = {
      app = { vpc_id = "vpc-0123456789abcdef0", region = "us-east-1" }
    }
  }

  assert {
    condition     = aws_cloudtrail.this[0].is_multi_region_trail && aws_cloudtrail.this[0].include_global_service_events
    error_message = "CIS 4.1: the trail must be multi-region and include global service events."
  }

  assert {
    condition     = aws_cloudtrail.this[0].enable_log_file_validation
    error_message = "CIS 4.2: log file validation must be enabled."
  }

  assert {
    condition     = aws_cloudtrail.this[0].kms_key_id == aws_kms_key.this["eu-west-1"].arn
    error_message = "CIS 4.5: the trail must be encrypted with the home-region CMK."
  }

  assert {
    condition     = alltrue([for key in aws_kms_key.this : key.enable_key_rotation]) && length(aws_kms_key.this) == 2
    error_message = "CIS 4.6: every CMK must rotate, and there must be one per region."
  }

  assert {
    condition     = output.config_recorder_regions == tolist(["eu-west-1", "us-east-1"])
    error_message = "CIS 4.3: AWS Config must record in every configured region."
  }

  assert {
    condition = (
      aws_config_configuration_recorder.this["eu-west-1"].recording_group[0].include_global_resource_types &&
      !aws_config_configuration_recorder.this["us-east-1"].recording_group[0].include_global_resource_types
    )
    error_message = "CIS 4.3: global resources must be recorded exactly once, in the home region."
  }

  assert {
    condition     = output.access_log_bucket_name == "cis-access-logs-123456789012-eu-west-1"
    error_message = "CIS 4.4: an access-log bucket must exist."
  }

  assert {
    condition     = aws_flow_log.this["app"].traffic_type == "REJECT" && aws_flow_log.this["app"].region == "us-east-1"
    error_message = "CIS 4.7: each listed VPC needs a flow log capturing rejected traffic, in its own region."
  }

  assert {
    condition     = [for s in aws_cloudtrail.this[0].advanced_event_selector : s.name] == ["Management events", "S3 object-level events", "Bedrock data events AWS::Bedrock::AgentAlias", "Bedrock data events AWS::Bedrock::FlowAlias", "Bedrock data events AWS::Bedrock::KnowledgeBase"]
    error_message = "CIS 4.1/4.8/4.9/7.4.1: the trail must record management, S3 object and Bedrock data events."
  }

  assert {
    condition     = !contains(flatten([for s in aws_cloudtrail.this[0].advanced_event_selector : [for f in s.field_selector : f.field] if s.name == "S3 object-level events"]), "readOnly")
    error_message = "CIS 4.8 + 4.9: with both controls on, S3 reads and writes are both recorded."
  }
}

run "write_only_s3_data_events" {
  module {
    source = "./modules/logging"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "4.9" = false, "7.4.1" = false }
    }
  }

  assert {
    condition = one(flatten([
      for s in aws_cloudtrail.this[0].advanced_event_selector :
      [for f in s.field_selector : f.equals if f.field == "readOnly"] if s.name == "S3 object-level events"
    ])) == "false"
    error_message = "CIS 4.8 only: the S3 selector must be restricted to write events."
  }

  assert {
    condition     = length(aws_cloudtrail.this[0].advanced_event_selector) == 2
    error_message = "Switching 7.4.1 off must remove the Bedrock selectors."
  }
}

run "controls_can_be_switched_off" {
  module {
    source = "./modules/logging"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "4.2" = false, "4.3" = false, "4.4" = false, "4.5" = false, "4.7" = false }
    }
    vpcs = {
      app = { vpc_id = "vpc-0123456789abcdef0", region = "eu-west-1" }
    }
  }

  assert {
    condition     = !aws_cloudtrail.this[0].enable_log_file_validation
    error_message = "4.2 off: log file validation must be disabled."
  }

  assert {
    condition     = length(output.kms_key_arns) == 0 && aws_cloudtrail.this[0].kms_key_id == null
    error_message = "4.5 off: no CMK may be created or used."
  }

  assert {
    condition     = length(output.config_recorder_regions) == 0 && output.config_bucket_name == null
    error_message = "4.3 off: AWS Config must not be deployed."
  }

  assert {
    condition     = output.access_log_bucket_name == null && length(output.flow_log_ids) == 0
    error_message = "4.4 and 4.7 off: no access-log bucket and no flow logs."
  }
}

run "no_trail_when_4_1_is_off" {
  module {
    source = "./modules/logging"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "4.1" = false }
    }
  }

  assert {
    condition     = output.cloudtrail_arn == null && output.cloudtrail_log_group_name == null && output.cloudtrail_bucket_name == null
    error_message = "4.1 off: no trail, log group or trail bucket may exist."
  }
}

run "rejects_accept_only_flow_logs" {
  command = plan

  module {
    source = "./modules/logging"
  }

  variables {
    flow_log_traffic_type = "ACCEPT"
  }

  expect_failures = [var.flow_log_traffic_type]
}

run "rejects_unsupported_retention" {
  command = plan

  module {
    source = "./modules/logging"
  }

  variables {
    log_retention_days = 100
  }

  expect_failures = [var.log_retention_days]
}

run "rejects_vpc_outside_configured_regions" {
  command = plan

  module {
    source = "./modules/logging"
  }

  variables {
    vpcs = {
      app = { vpc_id = "vpc-0123456789abcdef0", region = "ap-south-1" }
    }
  }

  expect_failures = [var.vpcs]
}

run "rejects_non_bedrock_data_event_types" {
  command = plan

  module {
    source = "./modules/logging"
  }

  variables {
    bedrock_data_event_resource_types = ["AWS::Lambda::Function"]
  }

  expect_failures = [var.bedrock_data_event_resource_types]
}
