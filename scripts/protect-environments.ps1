# Sets up the protection of the GitHub Environments (once, and again after changes):
#   prod     required reviewers, deployment only from main and from v* tags
#   staging  deployment only from main and from v* tags (no reviewers: staging is automatic)
# Why these refs: the Release workflow runs on a tag (v*, including hotfix tags), a manual
# "Run workflow" runs on a branch (main). Nothing else may deploy: a side branch with a changed
# deploy.yml could otherwise skip the gates.
#
# Needs: gh, signed in with a token that may administer the repository.
#
# Usage:  .\scripts\protect-environments.ps1 -Reviewer viertje
#         .\scripts\protect-environments.ps1 -Reviewer viertje,kollegin -PreventSelfReview   (team)
#         .\scripts\protect-environments.ps1 -ShowOnly                                       (just print the state)
#
# -PreventSelfReview: the person who started the run cannot approve it (four-eyes principle).
# Leave it off if there is only one person, otherwise nobody could ever approve (Testkonzept 11.7).
param(
    [string[]]$Reviewer = @(),
    [switch]$PreventSelfReview,
    [switch]$ShowOnly,
    [string]$Repo = "viertje/450-tictactest-ocv"
)

$ErrorActionPreference = "Stop"

function Show-Environment($name) {
    Write-Host "--- $name"
    gh api "repos/$Repo/environments/$name" --jq '{protection_rules: [.protection_rules[] | {type, prevent_self_review, reviewers: [.reviewers[]?.reviewer.login]}], deployment_branch_policy}'
    gh api "repos/$Repo/environments/$name/deployment-branch-policies" --jq '.branch_policies[] | "\(.type): \(.name)"'
}

function Set-RefPolicies($name) {
    # Only the listed refs may deploy to this environment.
    $existing = @(gh api "repos/$Repo/environments/$name/deployment-branch-policies" --jq '.branch_policies[] | "\(.type):\(.name)"')
    foreach ($policy in @(@{ name = "main"; type = "branch" }, @{ name = "v*"; type = "tag" })) {
        if ($existing -contains "$($policy.type):$($policy.name)") { continue }
        ($policy | ConvertTo-Json -Compress) | gh api --method POST "repos/$Repo/environments/$name/deployment-branch-policies" --input - | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Could not add the rule $($policy.type) $($policy.name) to $name" }
    }
}

if ($ShowOnly) { Show-Environment "staging"; Show-Environment "prod"; return }

if ($Reviewer.Count -eq 0) { throw "Name at least one reviewer for prod: -Reviewer <github-login>" }

$reviewers = @()
foreach ($login in $Reviewer) {
    $id = gh api "users/$login" --jq .id
    if ($LASTEXITCODE -ne 0) { throw "GitHub user '$login' not found" }
    $reviewers += @{ type = "User"; id = [int]$id }
}

foreach ($name in @("staging", "prod")) {
    $body = @{
        deployment_branch_policy = @{ protected_branches = $false; custom_branch_policies = $true }
    }
    if ($name -eq "prod") {
        $body.reviewers = $reviewers
        $body.prevent_self_review = [bool]$PreventSelfReview
    }
    $json = $body | ConvertTo-Json -Depth 5 -Compress
    $json | gh api --method PUT "repos/$Repo/environments/$name" --input - | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Could not protect '$name'. On a private repository, required reviewers and deployment rules need GitHub Pro, Team or Enterprise (free plans only get them for public repositories). Check: gh api repos/$Repo --jq .private"
    }
    Set-RefPolicies $name
}

Show-Environment "staging"
Show-Environment "prod"
Write-Host ""
Write-Host "Done. Check the output above: prod must list your reviewer, and both environments the rules branch main and tag v*."
