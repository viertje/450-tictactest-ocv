variable "region" {
  description = "AWS region. Learner Lab only allows us-east-1 and us-west-2."
  type        = string
  default     = "us-east-1"
}

variable "public_key_path" {
  description = "Path to the PUBLIC SSH key (.pub) of prod. The private key must sit next to it, outside the repo."
  type        = string
  default     = "~/.ssh/tictactest-prod.pub"
}
