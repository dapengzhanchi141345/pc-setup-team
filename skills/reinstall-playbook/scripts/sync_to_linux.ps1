<#
  sync_to_linux.ps1
  Bulk-copy a Windows folder to a school Linux box via rclone over SFTP.

  ONE-TIME SETUP
    1) Run:  .\sync_to_linux.ps1 -Bootstrap
       (downloads rclone.exe to E:\tools\rclone - never to C:)
    2) Run:  E:\tools\rclone\rclone.exe config
       Create a new remote of type "sftp", name it "school".
       host = Linux LAN IP or Tailscale IP, user = your Linux login, port = 22.
    3) Run this script with -Source and -Remote.

  USAGE
    .\sync_to_linux.ps1 -Source "E:\workbuddy" -Remote "school:/home/teacher/backup" -DryRun
    .\sync_to_linux.ps1 -Source "E:\workbuddy" -Remote "school:/home/teacher/backup"
    .\sync_to_linux.ps1 -Source "E:\workbuddy" -Remote "school:/home/teacher/backup" -Sync

    copy (default) = add/update only, never deletes anything on Linux.
    -Sync          = mirror mode, DELETES files on Linux that no longer exist on Windows.
    -DryRun        = preview only, transfers nothing.

  NOTE: this file is intentionally pure ASCII. Pass paths containing Chinese
  characters as command-line arguments, not inside this file.
#>
[CmdletBinding()]
param(
  [string]$Source,
  [string]$Remote,
  [string]$RcloneDir = "E:\tools\rclone",
  [int]$Transfers = 8,
  [int]$Checkers = 16,
  [switch]$DryRun,
  [switch]$Sync,
  [switch]$Bootstrap,
  [switch]$SkipCheck
)

$ErrorActionPreference = "Stop"
$RcloneExe = Join-Path $RcloneDir "rclone.exe"
$ZipUrl = "https://downloads.rclone.org/rclone-current-windows-amd64.zip"

if ($Bootstrap) {
  New-Item -ItemType Directory -Force -Path $RcloneDir | Out-Null
  $zip = Join-Path $RcloneDir "rclone.zip"
  Write-Host "[*] Downloading rclone to $RcloneDir ..." -ForegroundColor Cyan
  & curl.exe -L --fail --silent --show-error -o $zip $ZipUrl
  if (-not (Test-Path $zip)) { throw "Download failed. Get it manually: https://rclone.org/downloads/" }
  $tmp = Join-Path $RcloneDir "_unzip"
  Expand-Archive -Path $zip -DestinationPath $tmp -Force
  $found = Get-ChildItem -Path $tmp -Filter "rclone.exe" -Recurse | Select-Object -First 1
  if (-not $found) { throw "rclone.exe not found inside the downloaded zip." }
  Copy-Item $found.FullName $RcloneExe -Force
  Remove-Item $tmp -Recurse -Force
  Remove-Item $zip -Force
  Write-Host "[+] Installed: $RcloneExe" -ForegroundColor Green
  & $RcloneExe version
  if (-not $Source) { return }
}

if (-not (Test-Path $RcloneExe)) {
  throw "rclone.exe not found at $RcloneExe - run with -Bootstrap first."
}
if ([string]::IsNullOrWhiteSpace($Source) -or [string]::IsNullOrWhiteSpace($Remote)) {
  throw "Both -Source and -Remote are required. See the usage comment at the top."
}
if (-not (Test-Path -LiteralPath $Source)) {
  throw "Source folder does not exist: $Source"
}

# Edit this list to suit your data. These are safe defaults.
$Excludes = @(
  "Thumbs.db",
  "desktop.ini",
  "`$RECYCLE.BIN/**",
  "System Volume Information/**",
  "node_modules/**",
  "__pycache__/**",
  "*.tmp"
)

$rargs = @(
  $(if ($Sync) { "sync" } else { "copy" }),
  $Source,
  $Remote,
  "--transfers", $Transfers,
  "--checkers", $Checkers,
  "--retries", "5",
  "--low-level-retries", "10",
  "--stats", "30s",
  "--progress"
)
foreach ($e in $Excludes) { $rargs += @("--exclude", $e) }
if ($DryRun) { $rargs += "--dry-run" }

$logDir = Join-Path $PSScriptRoot "logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir ("rclone_{0}.log" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
$rargs += @("--log-file", $log, "--log-level", "INFO")

Write-Host "[*] Mode : $(if ($Sync) {'sync / mirror'} else {'copy / additive'})  DryRun=$DryRun" -ForegroundColor Cyan
Write-Host "[*] From : $Source"
Write-Host "[*] To   : $Remote"
Write-Host "[*] Log  : $log"
& $RcloneExe @rargs
if ($LASTEXITCODE -ne 0) { throw "rclone exited with code $LASTEXITCODE. Re-run the same command to resume." }
Write-Host "[+] Transfer finished." -ForegroundColor Green

if (-not $DryRun -and -not $SkipCheck) {
  Write-Host "[*] Verifying size + checksum ..." -ForegroundColor Cyan
  & $RcloneExe check $Source $Remote --one-way
  if ($LASTEXITCODE -ne 0) {
    throw "Verification reported differences. Re-run this script to fill the gaps."
  }
  Write-Host "[+] Verified: destination matches source." -ForegroundColor Green
}
Write-Host "[i] Re-run the same command any time - files already copied are skipped." -ForegroundColor Yellow
