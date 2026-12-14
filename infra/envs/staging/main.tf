# Environment: staging. Run `tofu init / plan / apply` HERE, in this folder: the state file
# next to this file belongs to this environment only. All resources are described once, in
# ../../modules/tictactest; this folder only chooses the values for staging.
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
  environment = "staging"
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

  region            = var.region
  public_key_path   = var.public_key_path
  ssh_allowed_cidrs = var.ssh_allowed_cidrs

  # Staging was the first environment and keeps its original resource names. Bucket names
  # are part of the frontend URL and the key pair name is part of the instance: renaming them
  # would rebuild the running environment. The Environment tag marks it as staging instead.
  name_prefix = "tictactest"

  environment_name = local.environment
}

# The resources used to live in the root module of infra/. These blocks tell OpenTofu that
# they are the same objects as before, now inside the module, so nothing is recreated.
# They can be removed once the apply has run.
moved {
  from = aws_key_pair.tictactest
  to   = module.tictactest.aws_key_pair.tictactest
}
moved {
  from = aws_security_group.app
  to   = module.tictactest.aws_security_group.app
}
moved {
  from = aws_eip.app
  to   = module.tictactest.aws_eip.app
}
moved {
  from = aws_instance.app
  to   = module.tictactest.aws_instance.app
}
moved {
  from = aws_eip_association.app
  to   = module.tictactest.aws_eip_association.app
}
moved {
  from = terraform_data.frontend_bucket
  to   = module.tictactest.terraform_data.frontend_bucket
}
moved {
  from = aws_s3_bucket_public_access_block.frontend
  to   = module.tictactest.aws_s3_bucket_public_access_block.frontend
}
moved {
  from = aws_s3_bucket_website_configuration.frontend
  to   = module.tictactest.aws_s3_bucket_website_configuration.frontend
}
moved {
  from = aws_s3_bucket_policy.frontend_public_read
  to   = module.tictactest.aws_s3_bucket_policy.frontend_public_read
}
moved {
  from = aws_s3_object.config
  to   = module.tictactest.aws_s3_object.config
}
moved {
  from = terraform_data.artifacts_bucket
  to   = module.tictactest.terraform_data.artifacts_bucket
}
moved {
  from = aws_s3_bucket_public_access_block.artifacts
  to   = module.tictactest.aws_s3_bucket_public_access_block.artifacts
}
