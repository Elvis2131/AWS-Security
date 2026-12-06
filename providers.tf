# One provider configuration is enough: regional resources set their own
# `region` argument (AWS provider v6+), so no provider aliases are needed.
provider "aws" {
  region = var.home_region
}
