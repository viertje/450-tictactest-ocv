# Module: one complete TicTacTest environment (instance, network, buckets, config).
# It is called once per environment from infra/envs/<environment>/. The provider and its
# default tags (Project, ManagedBy, Environment) are configured there, not here.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

# AMI IDs differ per region, so look up the latest Amazon Linux 2023 image
# instead of hard-coding an ID. (The instance ignores later AMI changes, see compute.tf.)
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Only the PUBLIC key is uploaded. The private key stays on this computer.
resource "aws_key_pair" "tictactest" {
  key_name   = "${var.name_prefix}-key"
  public_key = file(pathexpand(var.public_key_path))
}
