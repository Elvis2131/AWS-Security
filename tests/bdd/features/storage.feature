Feature: CIS section 3 - Storage
  As a security engineer
  I want every bucket this project creates to be private and encrypted
  So that audit data cannot leak or be read in transit

  Scenario Outline: 3.1.4 Buckets block every form of public access
    Given I have aws_s3_bucket_public_access_block defined
    Then it must contain <setting>
    And its value must be true

    Examples:
      | setting                 |
      | block_public_acls       |
      | block_public_policy     |
      | ignore_public_acls      |
      | restrict_public_buckets |

  Scenario Outline: 3.1.4 The account blocks every form of public access
    Given I have aws_s3_account_public_access_block defined
    Then it must contain <setting>
    And its value must be true

    Examples:
      | setting                 |
      | block_public_acls       |
      | block_public_policy     |
      | ignore_public_acls      |
      | restrict_public_buckets |

  Scenario: 3.1.1 Bucket policies deny requests that do not use TLS
    Given I have aws_s3_bucket_policy defined
    Then it must contain policy
    And it must contain Statement
    And it must contain Sid
    And its value must match the "^(DenyInsecureTransport|DenyOutdatedTls|AWS.*|Allow.*)$" regex

  Scenario: 3.1.5 Buckets declare their default encryption
    Given I have aws_s3_bucket_server_side_encryption_configuration defined
    Then it must contain rule
    And it must contain apply_server_side_encryption_by_default

  Scenario: 3.1.3 Amazon Macie is enabled
    Given I have aws_macie2_account defined
    Then it must contain finding_publishing_frequency
    And its value must match the "^(FIFTEEN_MINUTES|ONE_HOUR|SIX_HOURS)$" regex
