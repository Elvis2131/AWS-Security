Feature: CIS section 7 - Machine Learning (Amazon Bedrock)
  As a security engineer
  I want generative AI usage to be logged, filtered and private
  So that prompts and completions are governed like any other sensitive data

  Scenario Outline: 7.4.2 Model invocations are logged for every modality
    Given I have aws_bedrock_model_invocation_logging_configuration defined
    Then it must contain logging_config
    And it must contain <modality>
    And its value must be true

    Examples:
      | modality                        |
      | text_data_delivery_enabled      |
      | image_data_delivery_enabled     |
      | embedding_data_delivery_enabled |
      | video_data_delivery_enabled     |

  Scenario: 7.4.3 Invocation logs mask sensitive data
    Given I have aws_cloudwatch_log_data_protection_policy defined
    Then it must contain policy_document
    And it must contain Statement
    And it must contain Operation

  Scenario: 7.2.4 Guardrails configure content filters
    Given I have aws_bedrock_guardrail defined
    Then it must contain content_policy_config
    And it must contain filters_config
    And it must contain input_strength
    And its value must match the "^(LOW|MEDIUM|HIGH)$" regex

  Scenario: 7.2.5 Guardrails filter sensitive information
    Given I have aws_bedrock_guardrail defined
    Then it must contain sensitive_information_policy_config

  Scenario: 7.2.6 Guardrails check contextual grounding
    Given I have aws_bedrock_guardrail defined
    Then it must contain contextual_grounding_policy_config

  Scenario: 7.5.1 Bedrock endpoints use private DNS
    Given I have aws_vpc_endpoint defined
    When its vpc_endpoint_type is Interface
    Then it must contain private_dns_enabled
    And its value must be true

  Scenario: 7.1.5 Bedrock service roles guard against the confused deputy problem
    Given I have aws_iam_role defined
    When its name is acme-cis-bedrock-invocation-logging
    Then it must contain assume_role_policy
    And it must contain Statement
    And it must contain Condition
    And it must contain StringEquals
    And it must contain aws:SourceAccount
