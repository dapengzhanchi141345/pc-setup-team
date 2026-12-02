# Restore connections after Windows reinstall
# Auto: new SSH key -> install to remote machines -> rclone -> samba drives
# Run: powershell -ExecutionPolicy Bypass -File restore_after_reinstall.ps1
#
# !! SANITIZED VERSION !!
# Fill in YOUR machine list below before running. Never hardcode passwords
# in a public repo - the password is prompted at runtime.
$ErrorActionPreference = 'Continue'

# ==== EDIT THIS SECTION with your own environment ====
$MACHINES = @(
    @{IP='192.168.1.100'; User='youruser'},   # e.g. NAS / backup warehouse
    @{IP='192.168.1.101'; User='youruser2'}   # add or remove lines as needed
)
$WAREHOUSE_IP = '192.168.1.100'   # primary backup host for rclone remote
$WAREHOUSE_USER = 'youruser'
# ==== END OF EDIT SECTION ====

$SSHPUB = "$env:USERPROFILE\.ssh\id_ed25519.pub"
$SSHKEY = "$env:USERPROFILE\.ssh\id_ed25519"
$RCLONE_DIR = 'E:\tools\rclone'

$PW = Read-Host 'Enter the shared password for your machines (input hidden)'

Write-Host '=== [1/5] Generate new SSH key ==='
if (-not (Test-Path $SSHKEY)) {
    New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.ssh" | Out-Null
    ssh-keygen -t ed25519 -N '""' -f $SSHKEY -C workbuddy-restore
    Write-Host 'New key generated.'
} else {
    Write-Host 'Key already exists, keep it.'
}

Write-Host '=== [2/5] Prepare askpass helper (deleted after run) ==='
$askpass = Join-Path $env:TEMP 'wb_askpass.cmd'
Set-Content -Path $askpass -Value "@echo $PW" -Encoding Ascii
$env:SSH_ASKPASS = $askpass
$env:SSH_ASKPASS_REQUIRE = 'force'
$env:DISPLAY = 'dummy'

Write-Host '=== [3/5] Install pubkey to machines ==='
$pub = (Get-Content $SSHPUB -Raw).Trim()
foreach ($m in $MACHINES) {
    Write-Host ("-- {0}@{1}" -f $m.User, $m.IP)
    $cmd = "mkdir -p ~/.ssh && chmod 700 ~/.ssh && (grep -qF 'workbuddy-restore' ~/.ssh/authorized_keys 2>/dev/null || echo '$pub' >> ~/.ssh/authorized_keys) && chmod 600 ~/.ssh/authorized_keys && echo KEY_OK"
    cmd /c "ssh -o StrictHostKeyChecking=accept-new -o PreferredAuthentications=password -o PubkeyAuthentication=no $($m.User)@$($m.IP) ""$cmd""" | Select-Object -Last 1
}

Write-Host '=== [4/5] Install rclone ==='
if (-not (Test-Path "$RCLONE_DIR\rclone.exe")) {
    New-Item -ItemType Directory -Force -Path $RCLONE_DIR | Out-Null
    $zip = Join-Path $env:TEMP 'rclone.zip'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri 'https://downloads.rclone.org/rclone-current-windows-amd64.zip' -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $RCLONE_DIR -Force
    $exe = Get-ChildItem -Path $RCLONE_DIR -Filter rclone.exe -Recurse | Select-Object -First 1
    Copy-Item $exe.FullName "$RCLONE_DIR\rclone.exe" -Force
    Remove-Item $zip -Force
    Write-Host "rclone installed to $RCLONE_DIR"
} else {
    Write-Host 'rclone already present.'
}

Write-Host '=== [5/5] Write rclone.conf ==='
$conf = @"
[school]
type = sftp
host = $WAREHOUSE_IP
user = $WAREHOUSE_USER
key_file = $($SSHKEY -replace '\\','/')
known_hosts_file = none
"@
Set-Content -Path "$RCLONE_DIR\rclone.conf" -Value $conf -Encoding Ascii
& "$RCLONE_DIR\rclone.exe" --config "$RCLONE_DIR\rclone.conf" lsd school: | Select-Object -First 3
Write-Host 'rclone remote ready.'

# Optional: map samba drives (uncomment and edit if you use Samba shares)
<#
foreach ($m in $MACHINES) {
    cmd /c "net use S: /delete /y" 2>$null | Out-Null
    cmd /c "net use S: \\$($m.IP)\winshare /user:$($m.User) $PW /persistent:yes" | Select-Object -Last 1
}
#>

Remove-Item $askpass -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host '=== RESTORE DONE ==='
Write-Host 'SSH passwordless access to all machines is ready.'
