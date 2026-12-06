# Unit tests: modules/compute (CIS 6.1.1, 6.7) and modules/networking (CIS 6.5, 6.8)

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

run "compute_defaults" {
  module {
    source = "./modules/compute"
  }

  assert {
    condition     = output.ebs_encryption_regions == tolist(["eu-west-1", "us-east-1"]) && alltrue([for e in aws_ebs_encryption_by_default.this : e.enabled])
    error_message = "CIS 6.1.1: EBS encryption by default must be on in every configured region."
  }

  assert {
    condition = alltrue([
      for d in aws_ec2_instance_metadata_defaults.this :
      d.http_tokens == "required" && d.http_endpoint == "enabled" && d.http_put_response_hop_limit == 1
    ]) && length(aws_ec2_instance_metadata_defaults.this) == 2
    error_message = "CIS 6.7: IMDSv2 must be required by default in every configured region."
  }
}

run "compute_controls_can_be_switched_off" {
  module {
    source = "./modules/compute"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "6.1.1" = false, "6.7" = false }
    }
  }

  assert {
    condition     = length(output.ebs_encryption_regions) == 0 && length(output.imdsv2_regions) == 0
    error_message = "Disabled compute controls must deploy nothing."
  }
}

run "compute_rejects_invalid_hop_limit" {
  command = plan

  module {
    source = "./modules/compute"
  }

  variables {
    imds_hop_limit = 0
  }

  expect_failures = [var.imds_hop_limit]
}

run "networking_defaults" {
  module {
    source = "./modules/networking"
  }

  variables {
    vpcs = {
      app = {
        vpc_id          = "vpc-0123456789abcdef0"
        region          = "eu-west-1"
        route_table_ids = ["rtb-0123456789abcdef0"]
      }
      legacy = {
        vpc_id = "vpc-0fedcba9876543210"
        region = "us-east-1"
      }
    }
  }

  assert {
    condition     = toset(keys(aws_default_security_group.this)) == toset(["app", "legacy"])
    error_message = "CIS 6.5: the default security group of every listed VPC must be managed."
  }

  assert {
    condition     = alltrue([for sg in aws_default_security_group.this : length(sg.ingress) == 0 && length(sg.egress) == 0])
    error_message = "CIS 6.5: default security groups must have no inbound and no outbound rules."
  }

  assert {
    condition     = toset(keys(aws_vpc_endpoint.gateway)) == toset(["app/s3", "app/dynamodb"])
    error_message = "CIS 6.8: gateway endpoints are created only for VPCs that list route tables."
  }

  assert {
    condition     = aws_vpc_endpoint.gateway["app/s3"].service_name == "com.amazonaws.eu-west-1.s3" && aws_vpc_endpoint.gateway["app/s3"].vpc_endpoint_type == "Gateway"
    error_message = "CIS 6.8: the S3 endpoint must be a gateway endpoint in the VPC's region."
  }
}

run "networking_controls_can_be_switched_off" {
  module {
    source = "./modules/networking"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "6.5" = false, "6.8" = false }
    }
    vpcs = {
      app = {
        vpc_id          = "vpc-0123456789abcdef0"
        region          = "eu-west-1"
        route_table_ids = ["rtb-0123456789abcdef0"]
      }
    }
  }

  assert {
    condition     = length(output.locked_default_security_group_ids) == 0 && length(output.gateway_endpoint_ids) == 0
    error_message = "Disabled networking controls must deploy nothing."
  }
}

run "networking_rejects_unknown_gateway_service" {
  command = plan

  module {
    source = "./modules/networking"
  }

  variables {
    gateway_endpoint_services = ["sqs"]
  }

  expect_failures = [var.gateway_endpoint_services]
}

run "context_rejects_home_region_outside_regions" {
  command = plan

  module {
    source = "./modules/compute"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["us-east-1"]
    }
  }

  expect_failures = [var.context]
}

run "context_rejects_malformed_control_ids" {
  command = plan

  module {
    source = "./modules/compute"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "ebs-encryption" = false }
    }
  }

  expect_failures = [var.context]
}
