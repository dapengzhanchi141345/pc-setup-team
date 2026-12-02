#!/usr/bin/env bash
# setup_linux.sh - prepare the school Linux box to receive files from Windows.
# This version ASSUMES the account has sudo (a password prompt is fine).
#
# Usage:
#   bash setup_linux.sh                        # SSH + target dir + firewall
#   bash setup_linux.sh --with-samba           # + drag-and-drop network share
#   TARGET=/data/backup bash setup_linux.sh   # custom destination
#
# Pure ASCII on purpose. No interactive questions except sudo / smbpasswd.
set -uo pipefail

case "$(uname -s 2>/dev/null)" in
  MINGW*|MSYS*|CYGWIN*|Windows*)
    echo "[-] Wrong machine: this script must run ON THE LINUX BOX."
    echo "    You are in Git Bash / WSL-on-Windows, where sudo, apt-get and"
    echo "    systemctl do not exist, so it can never work here."
    echo "    Fix: on Windows run  .\\step1_paste_to_linux.ps1"
    echo "    then paste the copied command into the Linux terminal."
    exit 1 ;;
esac

WITH_SAMBA=0
for a in "$@"; do
  case "$a" in
    --with-samba) WITH_SAMBA=1 ;;
    -h|--help) echo "usage: bash setup_linux.sh [--with-samba]"; exit 0 ;;
    *) echo "unknown option: $a (use --with-samba or -h)"; exit 1 ;;
  esac
done

SUDO="sudo"
if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
elif ! command -v sudo >/dev/null 2>&1; then
  echo "[-] sudo not found and not running as root. Aborting."
  exit 1
fi
run() { if [ -z "$SUDO" ]; then "$@"; else $SUDO "$@"; fi; }

LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"

echo "================ Linux receiver setup ================"
echo "user     : $(whoami)"
echo "host     : $(hostname)"
if [ -r /etc/os-release ]; then . /etc/os-release; echo "distro   : ${PRETTY_NAME:-unknown}"; fi
echo "home     : $HOME"
echo "lan ip   : $LAN_IP"
echo "disk     :"
df -h "$HOME" | tail -1
echo

echo "--- 1. Target folder ---"
TARGET="${TARGET:-$HOME/backup_from_win}"
mkdir -p "$TARGET" || { echo "[-] cannot create $TARGET"; exit 1; }
chmod u+rwX "$TARGET"
echo "[+] ready: $TARGET"
echo

echo "--- 2. SSH server (for rclone / scp / rsync) ---"
if systemctl is-active --quiet ssh 2>/dev/null || systemctl is-active --quiet sshd 2>/dev/null || command -v sshd >/dev/null 2>&1; then
  echo "[+] SSH server is present."
else
  echo "[*] Installing openssh-server (sudo password may be requested) ..."
  if command -v apt-get >/dev/null 2>&1; then
    run apt-get update -qq && run apt-get install -y -qq openssh-server
  elif command -v dnf >/dev/null 2>&1; then
    run dnf install -y openssh-server
  elif command -v yum >/dev/null 2>&1; then
    run yum install -y openssh-server
  elif command -v pacman >/dev/null 2>&1; then
    run pacman -S --noconfirm openssh
  else
    echo "[-] Unsupported package manager - install openssh-server manually."
  fi
  run systemctl enable --now ssh 2>/dev/null || run systemctl enable --now sshd 2>/dev/null || true
fi
echo

echo "--- 3. Open the firewall ---"
if command -v ufw >/dev/null 2>&1; then
  run ufw allow OpenSSH >/dev/null 2>&1 && echo "[+] ufw: OpenSSH allowed"
elif command -v firewall-cmd >/dev/null 2>&1; then
  run firewall-cmd --add-service=ssh --permanent >/dev/null 2>&1
  run firewall-cmd --reload >/dev/null 2>&1 && echo "[+] firewalld: ssh allowed"
else
  echo "[i] No ufw/firewalld detected - nothing to change."
fi
echo "[!] If Windows still cannot connect, check the school router's AP/client isolation."
echo

echo "--- 4. Address to use on the Windows side ---"
if command -v tailscale >/dev/null 2>&1; then
  echo "Tailscale IP : $(tailscale ip -4 2>/dev/null | head -1)   <- use this across networks"
else
  echo "Tailscale    : not installed (only needed if the PCs are on different networks)"
fi
echo "LAN IP       : $LAN_IP"
echo "SSH login    : $(whoami)@${LAN_IP}   port 22"
echo

if [ "$WITH_SAMBA" -eq 1 ]; then
  echo "--- 5. Samba share for drag-and-drop ---"
  if ! command -v smbd >/dev/null 2>&1; then
    echo "[*] Installing samba ..."
    if command -v apt-get >/dev/null 2>&1; then
      run apt-get install -y -qq samba
    elif command -v dnf >/dev/null 2>&1 || command -v yum >/dev/null 2>&1; then
      run "$(command -v dnf || command -v yum)" install -y samba
    elif command -v pacman >/dev/null 2>&1; then
      run pacman -S --noconfirm samba
    fi
  fi
  CONF=/etc/samba/smb.conf
  if [ -f "$CONF" ] && ! grep -q '^\[winshare\]' "$CONF"; then
    printf '\n[winshare]\n   path = %s\n   browseable = yes\n   read only = no\n   guest ok = no\n   valid users = %s\n   create mask = 0644\n   directory mask = 0755\n' \
      "$TARGET" "$(whoami)" | $SUDO tee -a "$CONF" >/dev/null
    echo "[+] share [winshare] added"
  else
    echo "[i] share [winshare] already configured (or smb.conf missing)"
  fi
  run systemctl restart smbd 2>/dev/null || run systemctl restart smb 2>/dev/null || true
  run ufw allow Samba >/dev/null 2>&1 || true
  echo "[*] Now set your Samba password (type it twice):"
  $SUDO smbpasswd -a "$(whoami)"
  echo "[+] Windows path: \\\\${LAN_IP}\\winshare"
  echo
fi

echo "================ Summary ================"
echo "Destination : $TARGET"
echo "rclone      : rclone copy <SRC> school:$TARGET"
echo "SSH         : $(whoami)@${LAN_IP}:22"
if [ "$WITH_SAMBA" -eq 1 ]; then echo "SMB share   : \\\\${LAN_IP}\\winshare"; fi
echo "[i] Free space on target volume:"; df -h "$TARGET" | tail -1
echo "========================================"
