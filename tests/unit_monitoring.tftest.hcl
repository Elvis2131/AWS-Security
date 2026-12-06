# Unit tests: modules/monitoring (CIS 5.1-5.15)

mock_provider "aws" {
  source = "./tests/mocks"
}

variables {
  context = {
    account_id  = "123456789012"
    home_region = "eu-west-1"
    regions     = ["eu-west-1", "us-east-1"]
  }
  cloudtrail_log_group_name = "/aws/cloudtrail/cis-trail"
}

run "defaults_meet_the_benchmark" {
  module {
    source = "./modules/monitoring"
  }

  variables {
    alarm_subscriptions = [{ protocol = "email", endpoint = "security@example.com" }]
  }

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.this)) == toset([for n in range(1, 16) : "5.${n}"])
    error_message = "CIS 5.1-5.15: one alarm per control is required."
  }

  assert {
    condition     = toset(keys(aws_cloudwatch_log_metric_filter.this)) == toset(keys(aws_cloudwatch_metric_alarm.this))
    error_message = "Every alarm needs its metric filter."
  }

  assert {
    condition = alltrue([
      for id, alarm in aws_cloudwatch_metric_alarm.this :
      alarm.namespace == "CISBenchmark" && alarm.statistic == "Sum" && alarm.period == 300 && alarm.threshold == 1 &&
      alarm.comparison_operator == "GreaterThanOrEqualToThreshold" && alarm.evaluation_periods == 1 &&
      alarm.metric_name == aws_cloudwatch_log_metric_filter.this[id].metric_transformation[0].name
    ])
    error_message = "Alarms must use the benchmark's parameters and the metric of their own filter."
  }

  assert {
    condition     = alltrue([for alarm in aws_cloudwatch_metric_alarm.this : alarm.alarm_actions == toset([aws_sns_topic.alarms[0].arn])])
    error_message = "Every alarm must notify the SNS topic."
  }

  assert {
    condition     = length(aws_sns_topic_subscription.alarms) == 1
    error_message = "The topic needs the configured subscriber."
  }

  assert {
    condition     = strcontains(output.metric_filter_patterns["5.3"], "$.userIdentity.type = \"Root\"") && strcontains(output.metric_filter_patterns["5.3"], "$.userIdentity.invokedBy NOT EXISTS")
    error_message = "CIS 5.3: the root-usage pattern must match the benchmark."
  }

  assert {
    condition     = alltrue([for name in ["DisableKey", "ScheduleKeyDeletion", "kms.amazonaws.com"] : strcontains(output.metric_filter_patterns["5.7"], name)])
    error_message = "CIS 5.7: the CMK pattern must cover DisableKey and ScheduleKeyDeletion."
  }

  assert {
    condition     = !strcontains(output.metric_filter_patterns["5.2"], "IAMUser")
    error_message = "CIS 5.2: the default pattern must be the unrestricted variant."
  }
}

run "sso_variant_and_threshold_override" {
  module {
    source = "./modules/monitoring"
  }

  variables {
    sso_in_use       = true
    alarm_thresholds = { "5.1" = 5 }
  }

  assert {
    condition     = strcontains(output.metric_filter_patterns["5.2"], "$.userIdentity.type = \"IAMUser\"")
    error_message = "CIS 5.2: sso_in_use must select the IAM-user pattern."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.this["5.1"].threshold == 5 && aws_cloudwatch_metric_alarm.this["5.4"].threshold == 1
    error_message = "Threshold overrides must apply to the named control only."
  }
}

run "individual_alarms_can_be_switched_off" {
  module {
    source = "./modules/monitoring"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "5.1" = false, "5.15" = false }
    }
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.this) == 13 && !contains(keys(aws_cloudwatch_metric_alarm.this), "5.1") && !contains(keys(aws_cloudwatch_metric_alarm.this), "5.15")
    error_message = "Disabled controls must not create alarms."
  }
}

run "existing_topic_is_reused" {
  module {
    source = "./modules/monitoring"
  }

  variables {
    existing_sns_topic_arn = "arn:aws:sns:eu-west-1:123456789012:central-alerts"
  }

  assert {
    condition     = length(aws_sns_topic.alarms) == 0 && output.sns_topic_arn == "arn:aws:sns:eu-west-1:123456789012:central-alerts"
    error_message = "No topic may be created when an existing one is supplied."
  }
}

run "rejects_invalid_subscriber_email" {
  command = plan

  module {
    source = "./modules/monitoring"
  }

  variables {
    alarm_subscriptions = [{ protocol = "email", endpoint = "nobody" }]
  }

  expect_failures = [var.alarm_subscriptions]
}

run "rejects_threshold_for_unknown_control" {
  command = plan

  module {
    source = "./modules/monitoring"
  }

  variables {
    alarm_thresholds = { "5.16" = 2 }
  }

  expect_failures = [var.alarm_thresholds]
}

run "rejects_reserved_namespace" {
  command = plan

  module {
    source = "./modules/monitoring"
  }

  variables {
    metric_namespace = "AWS/CIS"
  }

  expect_failures = [var.metric_namespace]
}
