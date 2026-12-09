<#
.SYNOPSIS
  Publishes the public application form site (web/) to Vercel and records its
  address as PUBLIC_FORM_URL in .env.

.DESCRIPTION
  1. Writes web/config.js for the HOSTED project (public URL and publishable
     key only; never a secret key).
  2. Deploys web/ to Vercel production (needs `vercel login` once).
  3. Checks the site is reachable without a Vercel login and sets
     PUBLIC_FORM_URL in .env for the app's "Create link" screen.

  Usage (from HiringManagementSystem\):  .\deploy-web.cmd
#>
$ErrorActionPreference = 'Continue'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot

function Stop-WithMessage([string]$Message) {
  Write-Host ''
  Write-Host $Message -ForegroundColor Red
  exit 1
}

Write-Host 'Step 1/3: Write the hosted site configuration.'
& python tool\web_config.py hosted
if ($LASTEXITCODE -ne 0) { Stop-WithMessage 'Could not write web\config.js. Check SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in .env.' }

Write-Host 'Step 2/3: Deploy to Vercel.'
Push-Location web
try {
  if (-not (Test-Path '.vercel\project.json')) {
    & npx.cmd --yes vercel@latest link --yes --project gradgate-apply
    if ($LASTEXITCODE -ne 0) { Stop-WithMessage 'vercel link failed. Run: npx vercel login' }
  }
  $output = (& npx.cmd --yes vercel@latest deploy --prod --yes) 2>&1 | Out-String
} finally {
  Pop-Location
}
if ($output -notmatch '"productionUrl":\s*"(https://[^"]+)"') {
  Write-Host $output
  Stop-WithMessage 'Deployment did not report a production URL.'
}
$siteUrl = $Matches[1]

Write-Host 'Step 3/3: Verify and remember the address.'
try {
  $response = Invoke-WebRequest -Uri "$siteUrl/f/abcdefabcdef" -UseBasicParsing -TimeoutSec 30
  if ($response.StatusCode -ne 200 -or $response.Content -notmatch 'app.js') { throw 'unexpected page' }
} catch {
  Stop-WithMessage "$siteUrl is not publicly reachable. In Vercel: Project Settings -> Deployment Protection -> turn off for Production."
}
$envFile = Join-Path $projectRoot '.env'
$lines = @(Get-Content $envFile | Where-Object { $_ -notmatch '^\s*PUBLIC_FORM_URL\s*=' })
$lines += "PUBLIC_FORM_URL=$siteUrl"
Set-Content -Path $envFile -Value $lines -Encoding utf8

Write-Host ''
Write-Host "Form site ready: $siteUrl" -ForegroundColor Green
Write-Host 'Run .\run.cmd so the app builds links with this address.'
