Feature: CIS section 4 - Logging
  As a security engineer
  I want a tamper-evident record of account activity
  So that incidents can be investigated

  Scenario: 4.1 CloudTrail records every region
    Given I have aws_cloudtrail defined
    Then it must contain is_multi_region_trail
    And its value must be true

  Scenario: 4.2 CloudTrail log files are validated
    Given I have aws_cloudtrail defined
    Then it must contain enable_log_file_validation
    And its value must be true

  Scenario: 4.1 CloudTrail is recording, including global services
    Given I have aws_cloudtrail defined
    Then it must contain enable_logging
    And its value must be true

  Scenario: 4.1 CloudTrail includes global service events
    Given I have aws_cloudtrail defined
    Then it must contain include_global_service_events
    And its value must be true

  Scenario: 4.5 A customer-managed key exists with a 30 day deletion window
    Given I have aws_kms_key defined
    Then it must contain deletion_window_in_days
    And its value must be 30

  Scenario: 4.6 Customer-managed keys rotate
    Given I have aws_kms_key defined
    Then it must contain enable_key_rotation
    And its value must be true

  Scenario: 4.3 AWS Config records all supported resources
    Given I have aws_config_configuration_recorder defined
    Then it must contain recording_group
    And it must contain all_supported
    And its value must be true

  Scenario: 4.3 AWS Config recorders are switched on
    Given I have aws_config_configuration_recorder_status defined
    Then it must contain is_enabled
    And its value must be true

  Scenario: 4.7 VPC flow logs capture rejected traffic
    Given I have aws_flow_log defined
    Then it must contain traffic_type
    And its value must match the "^(REJECT|ALL)$" regex

  Scenario: Log groups have a retention period
    Given I have aws_cloudwatch_log_group defined
    Then it must contain retention_in_days
    And its value must be greater than 0
