variable "region" {
  description = "AWS region. Learner Lab only allows us-east-1 and us-west-2."
  type        = string
  default     = "us-east-1"
}

variable "public_key_path" {
  description = "Path to the PUBLIC SSH key (.pub) of this environment. The private key must sit next to it, outside the repo."
  type        = string
  default     = "~/.ssh/tictactest-aws.pub"
}

variable "ssh_allowed_cidrs" {
  description = "Who may reach SSH (port 22), e.g. [\"203.0.113.7/32\"]. Empty = port 22 stays closed (deployments use SSM, not SSH)."
  type        = list(string)
  default     = []
}
