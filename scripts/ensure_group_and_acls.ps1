
<#
.SYNOPSIS
  Idempotently enforces ADO permissions posture:
  - Creates a custom project group (TEAM_ADMIN_GROUP_NAME) in project scope.
  - Adds specified users (TEAM_USER_UPNS) to that group.
  - Adds the custom group into 'Contributors'.
  - Assigns the group as Team Administrators for TEAM_NAME.
  - Removes specific users from 'Project Administrators'.
  - (Optional) Authorizes SERVICE_CONNECTION_IDS for PIPELINE_IDS.

.REQUIREMENTS
  - Run in ADO pipeline with 'Allow scripts to access OAuth token' enabled.
  - Uses $env:SYSTEM_ACCESSTOKEN for REST calls (no PAT).
#>
param()
$ErrorActionPreference = 'Stop'

function Invoke-AdoRest {
  param(
    [Parameter(Mandatory)] [string] $Method,
    [Parameter(Mandatory)] [string] $Uri,
    [object] $Body
  )
  $headers = @{ Authorization = "Bearer $($env:SYSTEM_ACCESSTOKEN)"; 'Content-Type' = 'application/json' }
  if ($Body) { $json = ($Body | ConvertTo-Json -Depth 12); return Invoke-RestMethod -Method $Method -Uri $Uri -Headers $headers -Body $json }
  else { return Invoke-RestMethod -Method $Method -Uri $Uri -Headers $headers }
}

function Get-ProjectInfo {
  $base = "$($env:ADO_ORG_URL)/_apis/projects?api-version=7.1-preview.4"
  $p = (Invoke-AdoRest -Method GET -Uri $base).value | Where-Object { $_.name -eq $env:ADO_PROJECT }
  if (-not $p) { throw "Project '$($env:ADO_PROJECT)' not found." }
  $desc = Invoke-AdoRest -Method GET -Uri "$($env:ADO_ORG_URL)/_apis/graph/descriptors/$($p.id)?api-version=7.1-preview.1"
  return @{ id = $p.id; descriptor = $desc.value }
}

function Get-GroupByNameInProject([string] $projectDescriptor, [string] $name) {
  $groups = Invoke-AdoRest -Method GET -Uri "$($env:ADO_ORG_URL)/_apis/graph/groups?scopeDescriptor=$projectDescriptor&api-version=7.1-preview.1"
  return $groups.value | Where-Object { $_.displayName -eq $name }
}

function Ensure-CustomGroup([string] $projectDescriptor, [string] $groupName) {
  $existing = Get-GroupByNameInProject $projectDescriptor $groupName
  if ($existing) { return $existing }
  $body = @{ displayName = $groupName; description = "Team Admins for $($env:TEAM_NAME)" }
  return Invoke-AdoRest -Method POST -Uri "$($env:ADO_ORG_URL)/_apis/graph/groups?scopeDescriptor=$projectDescriptor&api-version=7.1-preview.1" -Body $body
}

function Resolve-DescriptorByUPN([string] $upn) {
  $body = @{ query = $upn; subjectKind = @('user','group'); }
  $res = Invoke-AdoRest -Method POST -Uri "$($env:ADO_ORG_URL)/_apis/graph/subjectquery?api-version=7.1-preview.1" -Body $body
  return $res?.results?.descriptor | Select-Object -First 1
}

function Ensure-Membership($memberDescriptor, $containerDescriptor) {
  $uri = "$($env:ADO_ORG_URL)/_apis/graph/memberships/$memberDescriptor/$containerDescriptor?api-version=7.1-preview.1"
  try { Invoke-AdoRest -Method PUT -Uri $uri | Out-Null } catch { if (-not $_.Exception.Message.Contains('already')) { throw } }
}

function Remove-Membership($memberDescriptor, $containerDescriptor) {
  $uri = "$($env:ADO_ORG_URL)/_apis/graph/memberships/$memberDescriptor/$containerDescriptor?api-version=7.1-preview.1"
  try { Invoke-AdoRest -Method DELETE -Uri $uri | Out-Null } catch { Write-Host "(skip) remove failed: $($_.Exception.Message)" }
}

function Get-TeamAdminGroup([string] $projectDescriptor, [string] $teamName) {
  $display = "$teamName Team Administrators"
  return Get-GroupByNameInProject $projectDescriptor $display
}

# --- Main ---
$proj = Get-ProjectInfo
$projectId = $proj.id
$projectDesc = $proj.descriptor

# Built-in groups
$projectAdmins = Get-GroupByNameInProject $projectDesc 'Project Administrators'
$contributors = Get-GroupByNameInProject $projectDesc 'Contributors'
if (-not $projectAdmins -or -not $contributors) { throw "Failed to resolve built-in groups in project scope." }

# Ensure custom group
$custom = Ensure-CustomGroup $projectDesc ($env:TEAM_ADMIN_GROUP_NAME)
Write-Host "Custom group: $($custom.displayName) [$($custom.descriptor)]"

# Add custom group into Contributors (inherit standard rights)
Ensure-Membership -memberDescriptor $custom.descriptor -containerDescriptor $contributors.descriptor

# Add users to custom group
if ($env:TEAM_USER_UPNS) {
  $upns = $env:TEAM_USER_UPNS -split ';' | Where-Object { $_ -and $_.Trim() -ne '' }
  foreach ($u in $upns) {
    $desc = Resolve-DescriptorByUPN $u.Trim()
    if ($desc) { Ensure-Membership -memberDescriptor $desc -containerDescriptor $custom.descriptor; Write-Host "Added $u" }
    else { Write-Warning "Could not resolve $u" }
  }
}

# Assign Team Administrators
$teamAdminGroup = Get-TeamAdminGroup $projectDesc ($env:TEAM_NAME)
if ($teamAdminGroup) { Ensure-Membership -memberDescriptor $custom.descriptor -containerDescriptor $teamAdminGroup.descriptor; Write-Host "Linked custom group to '$($teamAdminGroup.displayName)'" }
else { Write-Warning "Team admin group for '$($env:TEAM_NAME)' not found. Ensure the team exists." }

# Remove users from Project Administrators
if ($env:REMOVE_FROM_PROJECT_ADMINS_UPNS) {
  $rem = $env:REMOVE_FROM_PROJECT_ADMINS_UPNS -split ';' | Where-Object { $_ -and $_.Trim() -ne '' }
  foreach ($u in $rem) {
    $desc = Resolve-DescriptorByUPN $u.Trim()
    if ($desc) { Remove-Membership -memberDescriptor $desc -containerDescriptor $projectAdmins.descriptor; Write-Host "Removed $u from Project Administrators" }
  }
}

# Optional: authorize endpoints for pipelines
if ($env:PIPELINE_IDS -and $env:SERVICE_CONNECTION_IDS) {
  $pipes = $env:PIPELINE_IDS -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
  $scs   = $env:SERVICE_CONNECTION_IDS -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
  foreach ($pid in $pipes) {
    foreach ($sc in $scs) {
      $body = @{ resource = @{ id = $sc; type = 'endpoint' }; pipelines = @(@{ id = [int]$pid }) }
      $uri  = "$($env:ADO_ORG_URL)/$($env:ADO_PROJECT)/_apis/pipelines/pipelinePermissions/endpoint/$sc?api-version=7.1-preview.1"
      Invoke-AdoRest -Method PATCH -Uri $uri -Body $body | Out-Null
      Write-Host "Authorized pipeline $pid to endpoint $sc"
    }
  }
}

Write-Host "Permissions posture complete."
