#!/bin/bash
# Version 2.0.0-beta.1 - still in testing, but should be fine: validated against simulated smartctl responses, not yet proven on production hardware.
# Installs the SMART health MOTD script into /etc/update-motd.d.
# Usage: sudo scripts/install-smart-motd.sh

set -euo pipefail

SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/src/90-smart-health"
TARGET="/etc/update-motd.d/90-smart-health"
CACHE_PATH="/var/cache/smart-motd-status.txt"

echo "=== SMART MOTD Installer (v2.0 beta) ==="
echo "Note: v2.0 is still in testing but should be fine. The stable release is v1.0.0 on the main branch."

if [[ $EUID -ne 0 ]]; then
    echo "Error: Must run as root (sudo)."
    exit 1
fi

if [[ ! -f "$SOURCE" ]]; then
    echo "Error: $SOURCE not found. Run this from the repository folder."
    exit 1
fi

if ! command -v smartctl >/dev/null 2>&1; then
    echo "Error: smartctl not found. Install smartmontools first:"
    echo "  sudo apt install smartmontools"
    exit 1
fi

if [[ ! -d /etc/update-motd.d ]]; then
    echo "Error: /etc/update-motd.d does not exist (this installer targets Ubuntu/Debian with pam_motd)."
    exit 1
fi

# root:root, mode 755: pam_motd runs this as root and skips files that are not executable.
if [[ -t 0 ]]; then
    read -r -p "Continue installing v2.0 beta? [y/N] " answer
    [[ "$answer" =~ ^[Yy]$ ]] || { echo "Cancelled."; exit 1; }
fi

install -o root -g root -m 755 "$SOURCE" "$TARGET"
echo "Installed: $TARGET"

# Drop any old cached result so the next login shows fresh output.
rm -f "$CACHE_PATH"

if ! grep -q "pam_motd.so" /etc/pam.d/sshd 2>/dev/null; then
    echo "Warning: pam_motd.so not found in /etc/pam.d/sshd; the MOTD may not be shown on SSH login."
fi

echo
echo "Test run:"
"$TARGET"
