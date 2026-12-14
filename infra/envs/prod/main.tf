# Environment: prod. Run `tofu init / plan / apply` HERE, in this folder: the state file
# next to this file belongs to this environment only. All resources are described once, in
# ../../modules/tictactest; this folder only chooses the values for prod.
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

locals {
  environment = "prod"
}

# Credentials are NOT configured here; they come from the environment
# (AWS_SHARED_CREDENTIALS_FILE / AWS_CONFIG_FILE, see aws-school).
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "TicTacTest"
      ManagedBy   = "OpenTofu"
      Environment = local.environment
    }
  }
}

module "tictactest" {
  source = "../../modules/tictactest"

  region      = var.region
  name_prefix = "tictactest-prod"

  environment_name = local.environment

  # prod has its own SSH key, so a key of staging never opens prod and vice versa.
  public_key_path = var.public_key_path

  # No SSH from outside on prod: port 22 stays closed. Deployments use SSM.
  # Deliberately not a variable, so a personal .tfvars cannot open it by accident.
  ssh_allowed_cidrs = []
}
