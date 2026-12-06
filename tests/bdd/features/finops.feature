Feature: FinOps - cost governance
  As a platform owner
  I want to be told when spend drifts from the plan
  So that the security baseline and the workloads stay affordable

  Scenario: Budgets are monthly cost budgets in USD
    Given I have aws_budgets_budget defined
    Then it must contain time_unit
    And its value must be MONTHLY

  Scenario: Budgets alert somebody
    Given I have aws_budgets_budget defined
    Then it must contain notification
    And it must contain subscriber_email_addresses

  Scenario: Cost anomalies are monitored per service
    Given I have aws_ce_anomaly_monitor defined
    Then it must contain monitor_dimension
    And its value must be SERVICE

  Scenario: Cost anomalies are reported to somebody
    Given I have aws_ce_anomaly_subscription defined
    Then it must contain subscriber
    And it must contain address

  Scenario: Cost allocation tags are active
    Given I have aws_ce_cost_allocation_tag defined
    Then it must contain status
    And its value must be Active

  Scenario: Compute Optimizer is enrolled
    Given I have aws_computeoptimizer_enrollment_status defined
    Then it must contain status
    And its value must be Active

  Scenario: Audit logs are archived to cheaper storage
    Given I have aws_s3_bucket_lifecycle_configuration defined
    When it has rule
    And it has transition
    Then it must contain storage_class
    And its value must be GLACIER_IR
