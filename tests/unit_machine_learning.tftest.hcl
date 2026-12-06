# Unit tests: modules/machine_learning (CIS 7.1.4, 7.1.5, 7.2.4-7.2.6, 7.4.2, 7.4.3, 7.5.1)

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
    source = "./modules/machine_learning"
  }

  assert {
    condition     = toset(keys(aws_bedrock_model_invocation_logging_configuration.this)) == toset(["eu-west-1", "us-east-1"])
    error_message = "CIS 7.4.2: invocation logging must be enabled in every configured region."
  }

  assert {
    condition = alltrue([
      for cfg in aws_bedrock_model_invocation_logging_configuration.this :
      cfg.logging_config[0].text_data_delivery_enabled && cfg.logging_config[0].image_data_delivery_enabled &&
      cfg.logging_config[0].embedding_data_delivery_enabled && cfg.logging_config[0].video_data_delivery_enabled
    ])
    error_message = "CIS 7.4.2: every modality must be delivered by default."
  }

  assert {
    condition     = jsondecode(aws_iam_role.invocation_logging[0].assume_role_policy).Statement[0].Condition.StringEquals["aws:SourceAccount"] == "123456789012"
    error_message = "CIS 7.1.5: the Bedrock service role must pin aws:SourceAccount."
  }

  assert {
    condition     = jsondecode(aws_iam_role.invocation_logging[0].assume_role_policy).Statement[0].Condition.ArnLike["aws:SourceArn"] == ["arn:aws:bedrock:eu-west-1:123456789012:*", "arn:aws:bedrock:us-east-1:123456789012:*"]
    error_message = "CIS 7.1.5: the Bedrock service role must pin aws:SourceArn to this account's Bedrock resources."
  }

  assert {
    condition     = [for s in jsondecode(aws_cloudwatch_log_data_protection_policy.invocations["eu-west-1"].policy_document).Statement : s.Sid] == ["audit", "deidentify"]
    error_message = "CIS 7.4.3: the data protection policy must audit and mask."
  }

  assert {
    condition = alltrue([
      for g in aws_bedrock_guardrail.baseline :
      toset([for f in g.content_policy_config[0].filters_config : f.type]) == toset(["HATE", "INSULTS", "SEXUAL", "VIOLENCE", "MISCONDUCT", "PROMPT_ATTACK"])
    ]) && length(aws_bedrock_guardrail.baseline) == 2
    error_message = "CIS 7.2.4: the guardrail must configure all five harmful-content filters and prompt attack, in every region."
  }

  assert {
    condition = alltrue([
      for f in aws_bedrock_guardrail.baseline["eu-west-1"].content_policy_config[0].filters_config :
      f.input_strength == "HIGH" && f.output_strength == (f.type == "PROMPT_ATTACK" ? "NONE" : "HIGH")
    ])
    error_message = "CIS 7.2.4: filters must enforce on input and output; prompt attack on input only."
  }

  assert {
    condition     = length(aws_bedrock_guardrail.baseline["eu-west-1"].sensitive_information_policy_config[0].pii_entities_config) == 7
    error_message = "CIS 7.2.5: the guardrail must carry the PII policy."
  }

  assert {
    condition     = toset([for f in aws_bedrock_guardrail.baseline["eu-west-1"].contextual_grounding_policy_config[0].filters_config : f.type]) == toset(["GROUNDING", "RELEVANCE"])
    error_message = "CIS 7.2.6: the guardrail must check grounding and relevance."
  }

  assert {
    condition     = output.approved_models_policy_id == null && length(output.endpoint_ids) == 0
    error_message = "No SCP or endpoint may be created without their inputs."
  }
}

run "endpoints_and_scp" {
  module {
    source = "./modules/machine_learning"
  }

  variables {
    vpcs = {
      app = {
        vpc_id      = "vpc-0123456789abcdef0"
        region      = "eu-west-1"
        cidr_blocks = ["10.0.0.0/16"]
        subnet_ids  = ["subnet-0123456789abcdef0", "subnet-0fedcba9876543210"]
      }
      no-subnets = {
        vpc_id = "vpc-0fedcba9876543210"
        region = "us-east-1"
      }
    }
    endpoint_allowed_principal_arns = ["arn:aws:iam::123456789012:role/app"]
    approved_model_arns             = ["arn:aws:bedrock:*::foundation-model/anthropic.*"]
    scp_target_ids                  = ["ou-ab12-abcdefgh"]
  }

  assert {
    condition     = toset(keys(aws_vpc_endpoint.bedrock)) == toset(["app/bedrock", "app/bedrock-runtime"])
    error_message = "CIS 7.5.1: one endpoint per Bedrock API family, only in VPCs that list subnets."
  }

  assert {
    condition     = alltrue([for e in aws_vpc_endpoint.bedrock : e.private_dns_enabled && e.vpc_endpoint_type == "Interface"])
    error_message = "CIS 7.5.1: endpoints must be interface endpoints with private DNS."
  }

  assert {
    condition     = jsondecode(aws_vpc_endpoint.bedrock["app/bedrock-runtime"].policy).Statement[0].Principal.AWS == ["arn:aws:iam::123456789012:role/app"]
    error_message = "CIS 7.5.1: the endpoint policy must name the allowed principals."
  }

  assert {
    condition     = toset(jsondecode(aws_vpc_endpoint.bedrock["app/bedrock-runtime"].policy).Statement[0].Action) == toset(["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream", "bedrock:Converse", "bedrock:ConverseStream"])
    error_message = "CIS 7.5.1: the runtime endpoint policy must be scoped to the invocation actions."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.endpoints["app/10.0.0.0/16"].from_port == 443 && aws_vpc_security_group_ingress_rule.endpoints["app/10.0.0.0/16"].to_port == 443
    error_message = "CIS 7.5.1: the endpoint security group must admit HTTPS only."
  }

  assert {
    condition = (
      jsondecode(aws_organizations_policy.approved_models[0].content).Statement[0].Effect == "Deny" &&
      toset(jsondecode(aws_organizations_policy.approved_models[0].content).Statement[0].Action) == toset(["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream", "bedrock:Converse", "bedrock:ConverseStream"]) &&
      jsondecode(aws_organizations_policy.approved_models[0].content).Statement[0].NotResource == ["arn:aws:bedrock:*::foundation-model/anthropic.*"]
    )
    error_message = "CIS 7.1.4: the SCP must deny all four invocation actions outside the approved list."
  }

  assert {
    condition     = aws_organizations_policy_attachment.approved_models["ou-ab12-abcdefgh"].target_id == "ou-ab12-abcdefgh"
    error_message = "CIS 7.1.4: the SCP must be attached to each target."
  }
}

run "level_2_guardrail_policies_can_be_switched_off" {
  module {
    source = "./modules/machine_learning"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "7.2.5" = false, "7.2.6" = false, "7.4.3" = false, "7.1.5" = false }
    }
  }

  assert {
    condition = (
      length(aws_bedrock_guardrail.baseline["eu-west-1"].sensitive_information_policy_config) == 0 &&
      length(aws_bedrock_guardrail.baseline["eu-west-1"].contextual_grounding_policy_config) == 0
    )
    error_message = "7.2.5 and 7.2.6 off: the guardrail keeps only its content policy."
  }

  assert {
    condition     = length(aws_cloudwatch_log_data_protection_policy.invocations) == 0
    error_message = "7.4.3 off: no data protection policy."
  }

  assert {
    condition     = !can(jsondecode(aws_iam_role.invocation_logging[0].assume_role_policy).Statement[0].Condition)
    error_message = "7.1.5 off: the trust policy carries no source conditions."
  }
}

run "everything_can_be_switched_off" {
  module {
    source = "./modules/machine_learning"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "7.2.4" = false, "7.4.2" = false }
    }
  }

  assert {
    condition     = length(output.guardrails) == 0 && length(output.invocation_log_group_names) == 0 && output.invocation_logging_role_arn == null
    error_message = "7.2.4 and 7.4.2 off: no guardrail, log group or role."
  }
}

run "endpoints_require_named_principals" {
  command = plan

  module {
    source = "./modules/machine_learning"
  }

  variables {
    vpcs = {
      app = {
        vpc_id      = "vpc-0123456789abcdef0"
        region      = "eu-west-1"
        cidr_blocks = ["10.0.0.0/16"]
        subnet_ids  = ["subnet-0123456789abcdef0"]
      }
    }
  }

  expect_failures = [aws_security_group.endpoints]
}

run "rejects_unfiltered_guardrail_category" {
  command = plan

  module {
    source = "./modules/machine_learning"
  }

  variables {
    guardrail_filter_strengths = {
      HATE          = "HIGH"
      INSULTS       = "NONE"
      SEXUAL        = "HIGH"
      VIOLENCE      = "HIGH"
      MISCONDUCT    = "HIGH"
      PROMPT_ATTACK = "HIGH"
    }
  }

  expect_failures = [var.guardrail_filter_strengths]
}

run "rejects_missing_guardrail_category" {
  command = plan

  module {
    source = "./modules/machine_learning"
  }

  variables {
    guardrail_filter_strengths = {
      HATE = "HIGH"
    }
  }

  expect_failures = [var.guardrail_filter_strengths]
}

run "rejects_wildcard_endpoint_actions" {
  command = plan

  module {
    source = "./modules/machine_learning"
  }

  variables {
    endpoint_actions = { "bedrock-runtime" = ["bedrock:*"] }
  }

  expect_failures = [var.endpoint_actions]
}

run "rejects_out_of_range_grounding_threshold" {
  command = plan

  module {
    source = "./modules/machine_learning"
  }

  variables {
    guardrail_grounding_threshold = 1.5
  }

  expect_failures = [var.guardrail_grounding_threshold]
}
