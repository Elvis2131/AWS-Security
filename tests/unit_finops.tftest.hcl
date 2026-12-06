# Unit tests: modules/finops (cost governance; not part of the CIS benchmark)
# and the log-archiving options of modules/s3-secure-bucket.

mock_provider "aws" {
  source = "./tests/mocks"
}

variables {
  context = {
    account_id  = "123456789012"
    home_region = "eu-west-1"
    regions     = ["eu-west-1"]
  }
}

run "defaults_with_a_budget" {
  module {
    source = "./modules/finops"
  }

  variables {
    monthly_budget_usd  = 1000
    notification_emails = ["finops@example.com"]
  }

  assert {
    condition     = output.budget_names == tolist(["cis-monthly-account"])
    error_message = "An account-wide monthly budget must be created."
  }

  assert {
    condition = (
      aws_budgets_budget.this["account"].limit_amount == "1000" && aws_budgets_budget.this["account"].limit_unit == "USD" &&
      aws_budgets_budget.this["account"].time_unit == "MONTHLY" && aws_budgets_budget.this["account"].budget_type == "COST"
    )
    error_message = "The account budget must be a monthly USD cost budget of the configured amount."
  }

  assert {
    condition     = toset([for n in aws_budgets_budget.this["account"].notification : "${n.notification_type}:${n.threshold}"]) == toset(["ACTUAL:80", "ACTUAL:100", "FORECASTED:100"])
    error_message = "Default alerts: 80% and 100% actual, 100% forecasted."
  }

  assert {
    condition     = alltrue([for n in aws_budgets_budget.this["account"].notification : n.subscriber_email_addresses == toset(["finops@example.com"])])
    error_message = "Every budget alert must reach the configured recipients."
  }

  assert {
    condition     = aws_ce_anomaly_monitor.services[0].monitor_type == "DIMENSIONAL" && aws_ce_anomaly_monitor.services[0].monitor_dimension == "SERVICE"
    error_message = "Anomaly detection must monitor every AWS service."
  }

  assert {
    condition     = aws_ce_anomaly_subscription.this[0].frequency == "DAILY" && one(aws_ce_anomaly_subscription.this[0].subscriber).address == "finops@example.com"
    error_message = "Anomalies must be reported daily to the configured recipients."
  }

  assert {
    condition     = aws_computeoptimizer_enrollment_status.this[0].status == "Active"
    error_message = "Compute Optimizer must be enrolled."
  }

  assert {
    condition     = output.features == { budgets = true, anomaly_detection = true, compute_optimizer = true, cost_allocation_tags = false }
    error_message = "The features output must report what is deployed (no tag keys were given)."
  }
}

run "service_budgets_and_cost_allocation_tags" {
  module {
    source = "./modules/finops"
  }

  variables {
    monthly_budget_usd       = 1000
    notification_emails      = ["finops@example.com"]
    service_budgets_usd      = { "Amazon Bedrock" = 250 }
    cost_allocation_tag_keys = ["Owner", "Environment"]
    budget_alerts            = [{ threshold_percent = 50, type = "ACTUAL" }]
  }

  assert {
    condition     = output.budget_names == tolist(["cis-monthly-account", "cis-monthly-amazon-bedrock"])
    error_message = "A budget per listed service must be added to the account budget."
  }

  assert {
    condition     = one(aws_budgets_budget.this["Amazon Bedrock"].cost_filter).values == tolist(["Amazon Bedrock"])
    error_message = "A service budget must be filtered to its service."
  }

  assert {
    condition     = length(aws_budgets_budget.this["account"].notification) == 1
    error_message = "Custom alerts must replace the defaults."
  }

  assert {
    condition     = output.cost_allocation_tag_keys == tolist(["Environment", "Owner"]) && alltrue([for t in aws_ce_cost_allocation_tag.this : t.status == "Active"])
    error_message = "The listed tag keys must be activated as cost allocation tags."
  }
}

run "features_can_be_switched_off" {
  module {
    source = "./modules/finops"
  }

  variables {
    features = {
      budgets              = false
      anomaly_detection    = false
      compute_optimizer    = false
      cost_allocation_tags = false
    }
    monthly_budget_usd       = 1000
    cost_allocation_tag_keys = ["Owner"]
  }

  assert {
    condition     = output.features == { budgets = false, anomaly_detection = false, compute_optimizer = false, cost_allocation_tags = false }
    error_message = "Switching every feature off must leave nothing deployed."
  }

  assert {
    condition     = output.anomaly_monitor_arn == null && length(output.budget_names) == 0
    error_message = "No budget or monitor may exist when their features are off."
  }
}

run "warns_when_no_account_budget_is_set" {
  module {
    source = "./modules/finops"
  }

  variables {
    notification_emails = ["finops@example.com"]
  }

  expect_failures = [check.account_budget_is_set]
}

run "rejects_alerts_without_recipients" {
  command = plan

  module {
    source = "./modules/finops"
  }

  variables {
    monthly_budget_usd = 1000
  }

  expect_failures = [var.notification_emails]
}

run "rejects_invalid_recipient" {
  command = plan

  module {
    source = "./modules/finops"
  }

  variables {
    monthly_budget_usd  = 1000
    notification_emails = ["finops"]
  }

  expect_failures = [var.notification_emails]
}

run "rejects_non_positive_budget" {
  command = plan

  module {
    source = "./modules/finops"
  }

  variables {
    monthly_budget_usd  = 0
    notification_emails = ["finops@example.com"]
  }

  expect_failures = [var.monthly_budget_usd]
}

run "rejects_unknown_alert_type" {
  command = plan

  module {
    source = "./modules/finops"
  }

  variables {
    monthly_budget_usd  = 1000
    notification_emails = ["finops@example.com"]
    budget_alerts       = [{ threshold_percent = 80, type = "ESTIMATED" }]
  }

  expect_failures = [var.budget_alerts]
}

run "rejects_immediate_anomaly_frequency" {
  command = plan

  module {
    source = "./modules/finops"
  }

  variables {
    monthly_budget_usd  = 1000
    notification_emails = ["finops@example.com"]
    anomaly_frequency   = "IMMEDIATE"
  }

  expect_failures = [var.anomaly_frequency]
}

run "bucket_archives_old_objects" {
  module {
    source = "./modules/s3-secure-bucket"
  }

  variables {
    bucket_name     = "cis-test-123456789012-eu-west-1"
    region          = "eu-west-1"
    transition_days = 90
    expiration_days = 2555
  }

  assert {
    condition = (
      one(one(aws_s3_bucket_lifecycle_configuration.this[0].rule).transition).days == 90 &&
      one(one(aws_s3_bucket_lifecycle_configuration.this[0].rule).transition).storage_class == "GLACIER_IR"
    )
    error_message = "Objects must move to Glacier Instant Retrieval after transition_days."
  }
}

run "bucket_does_not_archive_by_default" {
  module {
    source = "./modules/s3-secure-bucket"
  }

  variables {
    bucket_name = "cis-test-123456789012-eu-west-1"
    region      = "eu-west-1"
  }

  assert {
    condition     = length(one(aws_s3_bucket_lifecycle_configuration.this[0].rule).transition) == 0
    error_message = "No transition may be configured unless transition_days is set."
  }
}

run "bucket_rejects_expiry_before_transition" {
  command = plan

  module {
    source = "./modules/s3-secure-bucket"
  }

  variables {
    bucket_name     = "cis-test-123456789012-eu-west-1"
    region          = "eu-west-1"
    transition_days = 90
    expiration_days = 60
  }

  expect_failures = [var.transition_days]
}

run "bucket_rejects_unknown_storage_class" {
  command = plan

  module {
    source = "./modules/s3-secure-bucket"
  }

  variables {
    bucket_name              = "cis-test-123456789012-eu-west-1"
    region                   = "eu-west-1"
    transition_days          = 90
    transition_storage_class = "COLD"
  }

  expect_failures = [var.transition_storage_class]
}
