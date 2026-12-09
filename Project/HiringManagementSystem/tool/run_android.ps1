<#
.SYNOPSIS
  Runs the connected app on an Android phone or emulator with one command.

.DESCRIPTION
  Reads ONLY the public SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY values from
  .env (server keys in that file are never read or passed to the app), picks an
  attached Android device and starts `flutter run`.

  Usage (from HiringManagementSystem\):
    .\run.cmd                   # hosted Supabase from .env, first Android device
    .\run.cmd -Emulator         # use (or boot) the emulator even if a phone is plugged in
    .\run.cmd -Device <id>      # a device from `flutter devices`, or an emulator name
    .\run.cmd -Local            # local Docker Supabase (debug only)
#>
[CmdletBinding()]
param(
  [string]$Device,
  [switch]$Emulator,
  [switch]$Local
)

# 'Continue': Windows PowerShell 5.1 turns redirected native stderr into a
# terminating error under 'Stop'. Failures are checked explicitly instead.
$ErrorActionPreference = 'Continue'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot

function Stop-WithMessage([string]$Message) {
  Write-Host ''
  Write-Host $Message -ForegroundColor Red
  exit 1
}

function Read-PublicEnvValue([string]$Name) {
  $envFile = Join-Path $projectRoot '.env'
  if (-not (Test-Path $envFile)) {
    Stop-WithMessage "Missing .env. Copy .env.example to .env and fill in SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY (Supabase dashboard -> Project Settings -> API Keys)."
  }
  foreach ($line in Get-Content $envFile) {
    if ($line -match "^\s*$Name\s*=\s*(.*)$") {
      return $Matches[1].Trim().Trim('"').Trim("'")
    }
  }
  return ''
}

function Get-AndroidDevices {
  $json = (& flutter devices --machine 2>$null) | Out-String
  $start = $json.IndexOf('[')
  if ($start -lt 0) { return @() }
  try { $devices = $json.Substring($start) | ConvertFrom-Json } catch { return @() }
  return @($devices | Where-Object { "$($_.targetPlatform)" -like 'android*' })
}

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Stop-WithMessage 'Flutter is not on PATH. Install Flutter or open a terminal where `flutter --version` works.'
}

# 1. Backend settings (public values only).
if ($Local) {
  Write-Host 'Reading local Supabase settings (Docker Desktop must be running)...'
  $statusJson = (& npx.cmd --yes supabase@3.5.0 status -o json 2>$null) | Out-String
  if ($LASTEXITCODE -ne 0 -or -not $statusJson.Trim()) {
    Stop-WithMessage 'Local Supabase is not running. Start Docker Desktop, then run: npx.cmd --yes supabase@3.5.0 start'
  }
  $brace = $statusJson.IndexOf('{')
  $status = $null
  if ($brace -ge 0) { try { $status = $statusJson.Substring($brace) | ConvertFrom-Json } catch { } }
  if (-not $status) {
    Stop-WithMessage 'Could not read local Supabase status. Start it with: npx.cmd --yes supabase@3.5.0 start'
  }
  $publishableKey = "$($status.PUBLISHABLE_KEY)"
  # adb reverse makes the PC's port reachable as 127.0.0.1 on phones and emulators.
  $supabaseUrl = 'http://127.0.0.1:54321'
} else {
  $supabaseUrl = (Read-PublicEnvValue 'SUPABASE_URL').TrimEnd('/')
  $publishableKey = Read-PublicEnvValue 'SUPABASE_PUBLISHABLE_KEY'
  if ($supabaseUrl -notmatch '^https://[^/\s]+$') {
    Stop-WithMessage 'SUPABASE_URL in .env must look like https://<project-ref>.supabase.co'
  }
}
if ($publishableKey -notmatch '^sb_publishable_\S+$') {
  Stop-WithMessage 'SUPABASE_PUBLISHABLE_KEY must be the public sb_publishable_... key. Never use the secret key in the app.'
}

# 2. Pick an Android device; boot an emulator if none is running.
$avdIds = @((& flutter emulators 2>$null) |
  Where-Object { $_ -match '^\s*\S+\s.*android\s*$' } |
  ForEach-Object { ($_.Trim() -split '\s+')[0] })
$avd = $null
if ($Device -and ($avdIds -contains $Device)) {
  # An emulator name such as Pixel_XL: use it if running, otherwise boot it.
  $avd = $Device
  $Device = $null
  $Emulator = $true
}
if ($Device -like 'emulator-*') {
  $Emulator = $true
}

$androidDevices = Get-AndroidDevices
if ($Device) {
  $target = $androidDevices | Where-Object { $_.id -eq $Device } | Select-Object -First 1
  if (-not $target -and -not $Emulator) {
    Stop-WithMessage "Android device '$Device' is not attached. Run: flutter devices"
  }
} elseif ($Emulator) {
  $target = $androidDevices | Where-Object { $_.emulator } | Select-Object -First 1
} else {
  $target = ($androidDevices | Where-Object { -not $_.emulator } | Select-Object -First 1)
  if (-not $target) { $target = $androidDevices | Select-Object -First 1 }
}

if (-not $target) {
  $emulatorLine = if ($avd) { $avd } else { $avdIds | Select-Object -First 1 }
  if (-not $emulatorLine) {
    Stop-WithMessage @'
No Android device found.
  Phone: Settings -> About phone -> tap "Build number" 7 times, then
         Settings -> Developer options -> turn on "USB debugging".
         Plug in with USB and tap "Allow" on the phone.
  Or create an emulator in Android Studio (Device Manager).
'@
  }
  $emulatorId = ($emulatorLine.Trim() -split '\s+')[0]
  Write-Host "No device attached. Starting emulator $emulatorId..."
  # Cold boot: apps restored from a quick-boot snapshot can render a black screen.
  & flutter emulators --launch $emulatorId --cold | Out-Null
  $deadline = (Get-Date).AddMinutes(3)
  while (-not $target -and (Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 5
    $target = Get-AndroidDevices | Where-Object { -not $Emulator -or $_.emulator } | Select-Object -First 1
  }
  if (-not $target) { Stop-WithMessage 'The emulator did not come online within 3 minutes. Try again once it has booted.' }
}

if ($Local) {
  $adb = Get-Command adb -ErrorAction SilentlyContinue
  if (-not $adb -and $env:LOCALAPPDATA) {
    $candidate = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
    if (Test-Path $candidate) { $adb = $candidate }
  }
  if (-not $adb) { Stop-WithMessage 'adb was not found. Add Android SDK platform-tools to PATH.' }
  & $adb -s $target.id reverse tcp:54321 tcp:54321 | Out-Null
}

$backend = if ($Local) { 'local Supabase' } else { ([Uri]$supabaseUrl).Host }
Write-Host "Running on $($target.name) ($($target.id)) against $backend"

# 3. Run. Arguments are passed as an array, so no quoting or line-break issues.
$flutterArgs = @(
  'run',
  '-d', $target.id,
  "--dart-define=SUPABASE_URL=$supabaseUrl",
  "--dart-define=SUPABASE_PUBLISHABLE_KEY=$publishableKey"
)
# Address of the public application form site (not a secret). Used to build the
# links HR shares. Local mode serves it with: python tool/serve_web.py
$formUrl = if ($Local) { 'http://127.0.0.1:8787' } else { Read-PublicEnvValue 'PUBLIC_FORM_URL' }
if ($formUrl) { $flutterArgs += "--dart-define=PUBLIC_FORM_URL=$formUrl" }
& flutter @flutterArgs
exit $LASTEXITCODE
