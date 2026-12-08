# Same outputs in every environment: scripts and the pipeline read them by name.
# Nothing here is a secret (see modules/tictactest/outputs.tf).

output "game_url" {
  description = "Where people play (the frontend)."
  value       = module.tictactest.game_url
}

output "console_url" {
  description = "The web console (ttyd), embedded by the frontend."
  value       = module.tictactest.console_url
}

output "version_url" {
  description = "Version of the deployed backend."
  value       = module.tictactest.version_url
}

output "elastic_ip" {
  description = "Fixed public address of the instance."
  value       = module.tictactest.elastic_ip
}

output "instance_id" {
  description = "EC2 instance ID."
  value       = module.tictactest.instance_id
}

output "frontend_bucket" {
  description = "Bucket that serves the frontend."
  value       = module.tictactest.frontend_bucket
}

output "artifact_bucket" {
  description = "Private bucket for release jars."
  value       = module.tictactest.artifact_bucket
}

output "ssh_command" {
  description = "SSH command (works only if ssh_allowed_cidrs contains your IP)."
  value       = module.tictactest.ssh_command
}

output "github_variables" {
  description = "Values for GitHub Environment variables (see scripts/set-github-variables.ps1)."
  value       = module.tictactest.github_variables
}
