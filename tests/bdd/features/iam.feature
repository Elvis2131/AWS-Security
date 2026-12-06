Feature: CIS section 2 - Identity and Access Management
  As a security engineer
  I want account-wide identity settings to follow the benchmark
  So that weak credentials and unmanaged access are prevented

  Scenario: 2.8 Passwords are at least 14 characters long
    Given I have aws_iam_account_password_policy defined
    Then it must contain minimum_password_length
    And its value must be greater and equal to 14

  Scenario: 2.9 The last 24 passwords cannot be reused
    Given I have aws_iam_account_password_policy defined
    Then it must contain password_reuse_prevention
    And its value must be 24

  Scenario: 2.3 A security contact is registered
    Given I have aws_account_alternate_contact defined
    Then it must contain alternate_contact_type
    And its value must be SECURITY

  Scenario: 2.15 A support role carries the AWS Support policy
    Given I have aws_iam_role_policy_attachment defined
    When its role is acme-cis-aws-support
    Then it must contain policy_arn
    And its value must match the ".*AWSSupportAccess$" regex

  Scenario: 2.18 External access analyzers exist
    Given I have aws_accessanalyzer_analyzer defined
    Then it must contain type
    And its value must match the "^(ACCOUNT|ORGANIZATION)$" regex

  Scenario: 2.1.2 Guardrail policies are service control policies
    Given I have aws_organizations_policy defined
    Then it must contain type
    And its value must be SERVICE_CONTROL_POLICY
