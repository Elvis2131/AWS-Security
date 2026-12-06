# Unit tests: modules/iam (CIS 2.3, 2.8, 2.9, 2.15, 2.18)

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
    source = "./modules/iam"
  }

  assert {
    condition     = aws_iam_account_password_policy.this[0].minimum_password_length == 14
    error_message = "CIS 2.8: minimum password length must default to 14."
  }

  assert {
    condition     = aws_iam_account_password_policy.this[0].password_reuse_prevention == 24
    error_message = "CIS 2.9: password reuse prevention must default to 24."
  }

  assert {
    condition     = aws_iam_role_policy_attachment.support[0].policy_arn == "arn:aws:iam::aws:policy/AWSSupportAccess"
    error_message = "CIS 2.15: the support role must carry AWSSupportAccess."
  }

  assert {
    condition     = jsondecode(aws_iam_role.support[0].assume_role_policy).Statement[0].Principal.AWS == ["arn:aws:iam::123456789012:root"]
    error_message = "CIS 2.15: the support role must trust this account by default."
  }

  assert {
    condition     = toset(keys(aws_accessanalyzer_analyzer.this)) == toset(["eu-west-1", "us-east-1"])
    error_message = "CIS 2.18: an access analyzer is required in every configured region."
  }

  assert {
    condition     = length(aws_account_alternate_contact.security) == 0
    error_message = "No security contact may be registered when none is supplied."
  }
}

run "security_contact_is_registered" {
  module {
    source = "./modules/iam"
  }

  variables {
    security_contact = {
      name  = "Security Operations"
      title = "SOC"
      email = "security@example.com"
      phone = "+44 20 7946 0000"
    }
  }

  assert {
    condition     = aws_account_alternate_contact.security[0].alternate_contact_type == "SECURITY"
    error_message = "CIS 2.3: the contact must be registered as the SECURITY alternate contact."
  }

  assert {
    condition     = aws_account_alternate_contact.security[0].email_address == "security@example.com"
    error_message = "CIS 2.3: the supplied email must be registered."
  }
}

run "every_control_can_be_switched_off" {
  module {
    source = "./modules/iam"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "2.3" = false, "2.8" = false, "2.9" = false, "2.15" = false, "2.18" = false }
    }
    security_contact = {
      name  = "Security Operations"
      title = "SOC"
      email = "security@example.com"
      phone = "+44 20 7946 0000"
    }
  }

  assert {
    condition = (
      length(aws_account_alternate_contact.security) == 0 &&
      length(aws_iam_account_password_policy.this) == 0 &&
      length(aws_iam_role.support) == 0 &&
      length(aws_accessanalyzer_analyzer.this) == 0
    )
    error_message = "Switching every IAM control off must leave nothing deployed."
  }
}

run "password_policy_survives_when_one_control_remains" {
  module {
    source = "./modules/iam"
  }

  variables {
    context = {
      account_id  = "123456789012"
      home_region = "eu-west-1"
      regions     = ["eu-west-1"]
      controls    = { "2.8" = false }
    }
  }

  assert {
    condition     = aws_iam_account_password_policy.this[0].password_reuse_prevention == 24
    error_message = "CIS 2.9 must still be enforced when only 2.8 is switched off."
  }
}

run "rejects_short_passwords" {
  command = plan

  module {
    source = "./modules/iam"
  }

  variables {
    password_minimum_length = 8
  }

  expect_failures = [var.password_minimum_length]
}

run "rejects_weak_reuse_prevention" {
  command = plan

  module {
    source = "./modules/iam"
  }

  variables {
    password_reuse_prevention = 5
  }

  expect_failures = [var.password_reuse_prevention]
}

run "rejects_invalid_security_contact_email" {
  command = plan

  module {
    source = "./modules/iam"
  }

  variables {
    security_contact = {
      name  = "Security Operations"
      title = "SOC"
      email = "not-an-email"
      phone = "+44 20 7946 0000"
    }
  }

  expect_failures = [var.security_contact]
}
