#!/bin/bash
# Uninstall script for SMART MOTD health check
# Usage: sudo ./uninstall-smart-motd.sh

set -euo pipefail

SCRIPT_PATH="/etc/update-motd.d/90-smart-health"
CACHE_PATH="/var/cache/smart-motd-status.txt"

echo "=== SMART MOTD Uninstaller ==="

# Check root
if [[ $EUID -ne 0 ]]; then
    echo "Error: Must run as root (sudo)."
    exit 1
fi

# Remove script
if [[ -f "$SCRIPT_PATH" ]]; then
    rm -f "$SCRIPT_PATH"
    echo "Removed: $SCRIPT_PATH"
else
    echo "Not found: $SCRIPT_PATH"
fi

# Remove cache
if [[ -f "$CACHE_PATH" ]]; then
    rm -f "$CACHE_PATH"
    echo "Removed: $CACHE_PATH"
else
    echo "Not found: $CACHE_PATH"
fi

# Verify PAM config
if grep -q "pam_motd.so" /etc/pam.d/sshd 2>/dev/null; then
    echo "Note: PAM MOTD is still enabled in /etc/pam.d/sshd."
else
    echo "Note: PAM MOTD disabled in /etc/pam.d/sshd."
fi

echo "Uninstall complete. Reconnect via SSH to verify."
