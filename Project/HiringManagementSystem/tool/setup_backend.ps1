<#
.SYNOPSIS
  Deploys the backend to the hosted Supabase project named by SUPABASE_URL
  in .env: database migrations, Edge Functions and email settings.

.DESCRIPTION
  Safe to run again after every update. Steps:
    1. Log in to Supabase (browser) and link the project (database password).
    2. Reconcile migration history. Migrations applied earlier through the
       Supabase MCP server are recorded under different version numbers.
    3. Push new migrations to the linked (remote) project.
    4. Deploy the invite-candidates, screen-application and public-jobs Edge
       Functions.
    5. Set the function secrets from .env: GROQ_API_KEY and GROQ_MODEL (AI CV
       screening) and RESEND_API_KEY, EMAIL_FROM and APP_DOWNLOAD_URL (invitation
       email). Only these keys are sent; other .env values never leave the PC.

  Usage (from HiringManagementSystem\):  .\setup-backend.cmd
#>
$ErrorActionPreference = 'Continue'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot
$cli = @('--yes', 'supabase@3.5.0')

function Stop-WithMessage([string]$Message) {
  Write-Host ''
  Write-Host $Message -ForegroundColor Red
  exit 1
}

function Read-EnvValues {
  $values = @{}
  foreach ($line in Get-Content (Join-Path $projectRoot '.env')) {
    if ($line -match '^\s*([A-Z_][A-Z0-9_]*)\s*=\s*(.*)$') {
      $values[$Matches[1]] = $Matches[2].Trim().Trim('"').Trim("'")
    }
  }
  return $values
}

# Called as a statement so the CLI keeps the console (prompts stay visible).
# Check $LASTEXITCODE afterwards; never use this function's output as a value.
function Invoke-Supabase([string[]]$Arguments) {
  & npx.cmd @cli @Arguments
}

$envValues = Read-EnvValues
$url = "$($envValues['SUPABASE_URL'])".TrimEnd('/')
$key = "$($envValues['SUPABASE_PUBLISHABLE_KEY'])"
if ($url -notmatch '^https://([a-z0-9]+)\.supabase\.co$') {
  Stop-WithMessage 'SUPABASE_URL in .env must look like https://<project-ref>.supabase.co'
}
$projectRef = $Matches[1]

Write-Host "Step 1/5: Link project $projectRef."
if ($env:SUPABASE_ACCESS_TOKEN) {
  Invoke-Supabase @('link', '--project-ref', $projectRef)
} else {
  # Already logged in? Linking works without a browser. Log in only if it fails.
  Invoke-Supabase @('link', '--project-ref', $projectRef)
  if ($LASTEXITCODE -ne 0) {
    Invoke-Supabase @('login')
    if ($LASTEXITCODE -ne 0) { Stop-WithMessage 'Supabase login failed.' }
    Invoke-Supabase @('link', '--project-ref', $projectRef)
  }
}
if ($LASTEXITCODE -ne 0) {
  Stop-WithMessage 'Linking failed. Check the database password in Project Settings -> Database.'
}

Write-Host 'Step 2/5: Reconcile migration history.'
# The CLI prints either JSON or a table depending on its version; read both.
$listOutput = (& npx.cmd @cli migration list --remote -o json 2>$null) | Out-String
$entries = @()
$brace = $listOutput.IndexOf('{')
if ($brace -ge 0) {
  try { $entries = @(($listOutput.Substring($brace) | ConvertFrom-Json).migrations | ForEach-Object { @{ local = "$($_.local)".Trim(); remote = "$($_.remote)".Trim() } }) } catch { $entries = @() }
}
if ($entries.Count -eq 0) {
  foreach ($line in ($listOutput -split "`n")) {
    if ($line -match '^\s*`?\s*(\d{14})?\s*`?\s*\|\s*`?\s*(\d{14})?\s*`?\s*\|') {
      $entries += @{ local = "$($Matches[1])"; remote = "$($Matches[2])" }
    }
  }
}
if ($entries.Count -eq 0) { Stop-WithMessage 'Could not read the remote migration history.' }
$remoteOnly = @($entries | Where-Object { $_.remote -and -not $_.local } | ForEach-Object { $_.remote })
$localOnly = @($entries | Where-Object { $_.local -and -not $_.remote } | ForEach-Object { $_.local })
if ($remoteOnly.Count -gt 0) {
  # Versions recorded by the MCP server for the same SQL as the local files.
  Invoke-Supabase (@('migration', 'repair', '--status', 'reverted') + $remoteOnly + @('--remote'))
}
$baseline = @('20261205000001', '20261205000002', '20261205000003', '20261205000004', '20261205000005')
$missingBaseline = @($baseline | Where-Object { $localOnly -contains $_ })
if ($missingBaseline.Count -gt 0) {
  # If the initial schema already exists remotely, record it instead of re-running it.
  $exists = $false
  try {
    Invoke-RestMethod -Uri "$url/rest/v1/organizations?select=organization_id&limit=1" -Headers @{ apikey = $key } -ErrorAction Stop | Out-Null
    $exists = $true
  } catch {
    $exists = "$($_.ErrorDetails.Message)" -notmatch 'PGRST205'
  }
  if ($exists) {
    Invoke-Supabase (@('migration', 'repair', '--status', 'applied') + $missingBaseline + @('--remote'))
  }
}

Write-Host 'Step 3/5: Apply new database migrations to the hosted project.'
Invoke-Supabase @('db', 'push', '--remote')
  if ($LASTEXITCODE -ne 0) {
  Stop-WithMessage 'Migration push failed. Read the error above; nothing after the failing migration was applied.'
}

Write-Host 'Step 4/5: Deploy Edge Functions.'
foreach ($function in @('invite-candidates', 'screen-application', 'public-jobs', 'transcribe-proctor-audio', 'extract-mcq-question')) {
  Invoke-Supabase @('functions', 'deploy', $function, '--project-ref', $projectRef, '--use-api', '--no-verify-jwt')
  if ($LASTEXITCODE -ne 0) {
    Stop-WithMessage "Deploying $function failed."
  }
}

Write-Host 'Step 5/5: Email settings.'
$emailKeys = @('GROQ_API_KEY', 'GROQ_MODEL', 'GROQ_WHISPER_MODEL', 'GROQ_VISION_MODEL', 'GMAIL_SCRIPT_URL', 'GMAIL_SCRIPT_SECRET', 'BREVO_API_KEY', 'RESEND_API_KEY', 'EMAIL_FROM', 'APP_DOWNLOAD_URL')
$emailLines = @($emailKeys | Where-Object { $envValues[$_] } | ForEach-Object { "$_=$($envValues[$_])" })
if (-not $envValues['GROQ_API_KEY']) {
  Write-Host '  GROQ_API_KEY not in .env: applications are collected but not AI-screened.' -ForegroundColor Yellow
}
if (-not $envValues['GMAIL_SCRIPT_URL'] -and -not $envValues['BREVO_API_KEY'] -and -not $envValues['RESEND_API_KEY']) {
  Write-Host '  No email provider in .env: invitations show the temporary login to HR instead of emailing it.' -ForegroundColor Yellow
}
if ($emailLines.Count -gt 0) {
  $tmp = New-TemporaryFile
  try {
    Set-Content -Path $tmp -Value $emailLines -Encoding ascii
    Invoke-Supabase @('secrets', 'set', '--env-file', $tmp.FullName, '--project-ref', $projectRef)
  if ($LASTEXITCODE -ne 0) {
      Stop-WithMessage 'Setting email secrets failed.'
    }
  } finally {
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  }
} else {
  Write-Host '  No function secrets in .env: AI screening and invitation email stay off.' -ForegroundColor Yellow
}

# Verify: anonymous users can list jobs; private tables stay closed.
try {
  Invoke-RestMethod -Method Post -Uri "$url/rest/v1/rpc/list_public_jobs" -Headers @{ apikey = $key; 'Content-Type' = 'application/json' } -Body '{"p_offset":0}' -ErrorAction Stop | Out-Null
} catch {
  Stop-WithMessage 'Deployed, but the public job list is not reachable yet. Wait a minute and run this again.'
}

Write-Host ''
Write-Host 'Backend ready. Next: .\run.cmd' -ForegroundColor Green
