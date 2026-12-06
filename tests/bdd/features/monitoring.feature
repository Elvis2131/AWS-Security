Feature: CIS section 5 - Monitoring
  As a security engineer
  I want an alarm for every sensitive change
  So that the security team is told when it happens

  Scenario: 5.1-5.15 Alarms fire on the first matching event window
    Given I have aws_cloudwatch_metric_alarm defined
    Then it must contain comparison_operator
    And its value must be GreaterThanOrEqualToThreshold

  Scenario: 5.1-5.15 Alarms sum events in the benchmark namespace
    Given I have aws_cloudwatch_metric_alarm defined
    Then it must contain statistic
    And its value must be Sum

  Scenario: 5.1-5.15 The alarm topic has a subscriber
    Given I have aws_sns_topic_subscription defined
    Then it must contain protocol
    And its value must match the "^(email|email-json|https|sqs|lambda|sms)$" regex

  Scenario: 5.1-5.15 Metric filters count matching events
    Given I have aws_cloudwatch_log_metric_filter defined
    Then it must contain metric_transformation
    And it must contain value
    And its value must be 1

  Scenario: 5.16 Security Hub is enabled
    Given I have aws_securityhub_account defined
    Then it must contain auto_enable_controls
    And its value must be true

  Scenario: Detective rules are AWS managed rules
    Given I have aws_config_config_rule defined
    Then it must contain source
    And it must contain owner
    And its value must be AWS
