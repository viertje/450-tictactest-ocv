# Copies the OpenTofu outputs of ONE environment into the variables of the GitHub Environment
# with the same name (not secrets: they are addresses and names). Run it after every
# `tofu apply` that created new resources, for example after `tofu destroy` + `tofu apply`.
#
# The environment is a required parameter on purpose: there is no default, so a value of
# staging can never land in prod by accident. The values are read from infra/envs/<environment>.
#
# Variables that are the same in both environments (AWS_REGION) stay repository variables
# and are skipped here. The GitHub Environment is created if it does not exist yet.
#
# Needs: gh (signed in) and tofu. Usage:
#   .\scripts\set-github-variables.ps1 -Environment staging
#   .\scripts\set-github-variables.ps1 -Environment prod
param(
    [Parameter(Mandatory = $true)][ValidateSet("staging", "prod")][string]$Environment,
    [string]$InfraDir = "$PSScriptRoot\..\infra\envs\$Environment",
    [string]$Repo = "viertje/450-tictactest-ocv"
)

$ErrorActionPreference = "Stop"

$repositoryLevel = @("AWS_REGION")

Write-Host "Environment: $($Environment.ToUpper())  (OpenTofu state: $InfraDir)"

$json = tofu "-chdir=$InfraDir" output -json github_variables
if ($LASTEXITCODE -ne 0) { throw "tofu output failed. Did 'tofu apply' run in $InfraDir?" }

# There is no gh command for creating an environment, so the API is used. It does nothing
# if the environment already exists.
gh api --method PUT "repos/$Repo/environments/$Environment" --silent
if ($LASTEXITCODE -ne 0) { throw "Could not create or update the GitHub Environment '$Environment'." }

$variables = $json | ConvertFrom-Json
foreach ($entry in $variables.PSObject.Properties) {
    if ($repositoryLevel -contains $entry.Name) {
        Write-Host "skip $($entry.Name) (repository variable, same for both environments)"
        continue
    }
    gh variable set $entry.Name --repo $Repo --env $Environment --body $entry.Value
    if ($LASTEXITCODE -ne 0) { throw "gh variable set $($entry.Name) failed" }
    Write-Host "set  $($entry.Name) in $Environment"
}

Write-Host ""
Write-Host "Now in GitHub ($Environment):"
gh variable list --repo $Repo --env $Environment
