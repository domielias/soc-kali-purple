#!/usr/bin/env bash
# T-08 Linux (T1562.001): systemctl stop auditd. LITERAL (docs/bitacora.md:1032).
set -euo pipefail

if [ "${1:-}" = "--revertir" ]; then
  sudo systemctl start auditd
  systemctl is-active auditd
  exit 0
fi

echo "t_attack=$(date -u -Is)"
sudo systemctl stop auditd
echo "fin=$(date -u -Is)"
