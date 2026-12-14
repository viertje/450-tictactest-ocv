# Deploys one published release BY HAND, with the deployment steps of the pipeline (deploy.yml).
# Needs: the lab running, `aws-school` active in this terminal, gh (signed in), tofu.
#
# prod is NOT deployed from here in normal operation: the Deploy workflow checks the gates
# (approved acceptance protocol, same artifacts as staging, approval by a reviewer), this script
# checks none of them. It stays as the way out when GitHub Actions itself is unavailable, and
# prod then needs -EmergencyBypassGates plus a typed confirmation. Tell the team and write the
# deployment into the protocol of the release afterwards (Testkonzept, Abschnitt 11).
#
# Usage:  .\scripts\deploy-manual.ps1 -Version 1.1.0                      (staging, the default)
#         .\scripts\deploy-manual.ps1 -Version 1.1.4 -Environment prod
#         .\scripts\deploy-manual.ps1 -Version 1.2.0 -SkipBackend      (frontend only)
# The environment decides which OpenTofu state (infra/envs/<environment>) the addresses
# and names are read from.
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [ValidateSet("staging", "prod")][string]$Environment = "staging",
    [string]$InfraDir = "$PSScriptRoot\..\infra\envs\$Environment",
    [string]$Repo = "viertje/450-tictactest-ocv",
    [switch]$SkipBackend,
    [switch]$SkipFrontend,
    [switch]$EmergencyBypassGates
)

$ErrorActionPreference = "Stop"

function Invoke-Checked {
    $command = $args[0]
    $arguments = @($args | Select-Object -Skip 1)
    & $command @arguments
    if ($LASTEXITCODE -ne 0) { throw "Command failed: $command $arguments" }
}

if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version must look like 1.2.0 (no leading v)" }

# 0a. prod only with the gates switched off on purpose.
if ($Environment -eq "prod") {
    if (-not $EmergencyBypassGates) {
        throw "prod is deployed with the Deploy workflow (gates and approval). If GitHub Actions is not available: -EmergencyBypassGates."
    }
    $typed = Read-Host "This skips ALL gates and the approval for prod. Type the version ($Version) to continue"
    if ($typed -ne $Version) { throw "Aborted." }
}

# 0. Safety: only run against the Learner Lab account (role voclabs), never the company account.
$arn = aws sts get-caller-identity --query Arn --output text 2>$null
if ($LASTEXITCODE -ne 0 -or $arn -notmatch 'voclabs') {
    throw "Not signed in to the Learner Lab (got: '$arn'). Run aws-school in this terminal first, then try again."
}

# 1. Addresses and names come from the infrastructure (OpenTofu outputs of THIS environment).
Write-Host "Deploying $Version to $($Environment.ToUpper()) (state: $InfraDir)"
$out = tofu "-chdir=$InfraDir" output -json | ConvertFrom-Json
$instanceId = $out.instance_id.value
$artifactBucket = $out.artifact_bucket.value
$frontendBucket = $out.frontend_bucket.value
$versionUrl = $out.version_url.value
$frontendUrl = "http://" + ($out.game_url.value -replace '^http://', '').TrimEnd('/')
if (-not $instanceId -or -not $artifactBucket -or -not $frontendBucket) {
    throw "OpenTofu outputs are empty - is infra/terraform.tfstate present? Run 'tofu -chdir=infra output' to check."
}

# 2. The deployed files are the release assets, never a local build.
$assets = Join-Path $env:TEMP "tictactest-$Version"
if (Test-Path $assets) { Remove-Item $assets -Recurse -Force }
Invoke-Checked gh release download "v$Version" --repo $Repo --dir $assets

if (-not $SkipBackend) {
    # 3. Jar -> private bucket, then the instance fetches it and restarts the service.
    Invoke-Checked aws s3 cp "$assets\tictactest-$Version.jar" "s3://$artifactBucket/releases/$Version/tictactest-$Version.jar"

    $params = Join-Path $env:TEMP "ssm-params.json"
    ('{"commands":["/usr/local/bin/tictactest-deploy ' + $Version + '"]}') | Set-Content $params -Encoding ascii
    $commandId = aws ssm send-command --instance-ids $instanceId --document-name AWS-RunShellScript `
        --parameters "file://$params" --query Command.CommandId --output text
    if ($LASTEXITCODE -ne 0) { throw "send-command failed (is the instance registered in SSM?)" }

    aws ssm wait command-executed --command-id $commandId --instance-id $instanceId
    $waitFailed = ($LASTEXITCODE -ne 0)
    aws ssm get-command-invocation --command-id $commandId --instance-id $instanceId `
        --query "{status: Status, output: StandardOutputContent, errors: StandardErrorContent}" --output yaml
    if ($waitFailed) { throw "The deploy script failed on the instance (see output above)." }

    # 4. Check that exactly this version is running.
    $running = ""
    for ($i = 1; $i -le 24; $i++) {
        try { $running = (Invoke-RestMethod $versionUrl -TimeoutSec 5).ToString().Trim() } catch { $running = "" }
        if ($running -eq $Version) { break }
        Start-Sleep -Seconds 5
    }
    if ($running -ne $Version) { throw "Backend reports '$running', expected $Version" }
    Write-Host "Backend reports $running"
}

if (-not $SkipFrontend) {
    # 5. Frontend: replace the bucket content, but keep config.js (written by OpenTofu).
    $site = Join-Path $assets "site"
    Expand-Archive "$assets\tictactest-frontend-$Version.zip" -DestinationPath $site -Force
    # cp uploads every file. sync alone skips files with the same size and an older timestamp
    # (e.g. version.txt 1.1.0 -> 1.1.1, or a colour change in style.css), so it would miss real changes.
    Invoke-Checked aws s3 cp $site "s3://$frontendBucket" --recursive --exclude "config.js"
    Invoke-Checked aws s3 sync $site "s3://$frontendBucket" --delete --exclude "config.js"

    $served = (Invoke-RestMethod "$frontendUrl/version.txt" -TimeoutSec 10).ToString().Trim()
    if ($served -ne $Version) { throw "Frontend serves '$served', expected $Version" }
    Write-Host "Frontend serves $served"
}

Write-Host "Done. Play at: $($out.game_url.value)"
