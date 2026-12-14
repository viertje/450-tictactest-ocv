# Runs the environment tests (Gradle task environmentTest) against ONE deployed environment.
# The addresses are read from the OpenTofu outputs of that environment, so nothing is typed by
# hand and nothing is hard-wired. The tests only read; they change nothing in the environment.
#
# The environment is a required parameter on purpose, like in set-github-variables.ps1.
# Needs: tofu and the OpenTofu state of the environment (no AWS credentials: outputs come from the state).
# Usage:
#   .\scripts\run-environment-tests.ps1 -Environment staging
#   .\scripts\run-environment-tests.ps1 -Environment prod
param(
    [Parameter(Mandatory = $true)][ValidateSet("staging", "prod")][string]$Environment,
    [string]$InfraDir = "$PSScriptRoot\..\infra\envs\$Environment"
)

$ErrorActionPreference = "Stop"

function Get-TofuOutput([string]$Name) {
    $value = tofu "-chdir=$InfraDir" output -raw $Name
    if ($LASTEXITCODE -ne 0) { throw "tofu output $Name failed. Did 'tofu apply' run in $InfraDir?" }
    return $value.Trim()
}

$env:TARGET_ENVIRONMENT = $Environment
$env:FRONTEND_URL = (Get-TofuOutput "game_url").TrimEnd("/")
$env:VERSION_URL = Get-TofuOutput "version_url"
$env:CONSOLE_URL = Get-TofuOutput "console_url"

Write-Host "Environment tests against $($Environment.ToUpper())"
Write-Host "  frontend: $env:FRONTEND_URL"
Write-Host "  version:  $env:VERSION_URL"
Write-Host "  console:  $env:CONSOLE_URL"

& "$PSScriptRoot\..\gradlew.bat" environmentTest
exit $LASTEXITCODE
