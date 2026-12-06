plugin "terraform" {
  enabled = true
  preset  = "all"
}

plugin "aws" {
  enabled = true
  version = "0.27.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

# Provider and Terraform version pins live once in modules/_shared/versions.tf
# and are symlinked everywhere; the standard-layout rule does not follow that.
rule "terraform_standard_module_structure" {
  enabled = false
}
