Feature: CIS section 6 - Networking and compute
  As a security engineer
  I want secure defaults for networks and instances
  So that new workloads start from a hardened baseline

  Scenario: 6.1.1 EBS volumes are encrypted by default
    Given I have aws_ebs_encryption_by_default defined
    Then it must contain enabled
    And its value must be true

  Scenario: 6.7 New instances require IMDSv2
    Given I have aws_ec2_instance_metadata_defaults defined
    Then it must contain http_tokens
    And its value must be required

  Scenario: 6.5 Default security groups allow no inbound traffic
    Given I have aws_default_security_group defined
    Then it must not contain ingress

  Scenario: 6.5 Default security groups allow no outbound traffic
    Given I have aws_default_security_group defined
    Then it must not contain egress

  Scenario Outline: 6.3 / 6.4 No security group opens administration ports to the internet
    Given I have AWS Security Group defined
    Then it must not have <protocol> protocol and port <port> for 0.0.0.0/0

    Examples:
      | protocol | port |
      | tcp      | 22   |
      | tcp      | 3389 |
      | tcp      | 445  |

  Scenario: 6.8 Gateway endpoints exist for the listed VPCs
    Given I have aws_vpc_endpoint defined
    Then it must contain vpc_endpoint_type
    And its value must match the "^(Gateway|Interface)$" regex
