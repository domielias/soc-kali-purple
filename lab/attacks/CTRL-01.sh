#!/usr/bin/env bash
# CTRL-01: SSH administrativo legítimo. RECONSTRUIDO (el procedimiento está
# descrito en evidencias/CTRL/README.md, sin script). Clave temporal
# generada y borrada en la misma ejecución. Se lanza desde soc-kali-purple
# (10.10.10.10 -> victima-linux), igual que la ejecución original.
set -euo pipefail
source /vagrant-attacks/lib.sh
OBJETIVO="${1:?uso: CTRL-01.sh <ip-victima-linux>}"
guardar_destino "$OBJETIVO"

# sshpass lo instala el provisioner 00-kali-purple.sh (D-21; corregido el
# 2026-11-16: instalarlo aquí, dentro de la ventana medida, contaminaba
# CTRL-01 con un "dpkg half configured" propio, nivel 7).
command -v sshpass >/dev/null 2>&1 || {
  echo "ABORTADO: falta sshpass; reaplicar 'vagrant provision --provision-with base'." >&2
  exit 1
}

CLAVE=$(mktemp -u)
trap 'rm -f "$CLAVE" "$CLAVE.pub"' EXIT
ssh-keygen -t ed25519 -f "$CLAVE" -N "" -C "ctrl01-tfm" -q

sshpass -p vagrant ssh-copy-id -i "$CLAVE.pub" -o StrictHostKeyChecking=no vagrant@"$OBJETIVO" > /dev/null 2>&1

echo "t_attack=$(date -u -Is)"
ssh -i "$CLAVE" -o StrictHostKeyChecking=no vagrant@"$OBJETIVO" \
  'hostname; uptime; df -h /; systemctl is-active ssh wazuh-agent auditd'
echo "fin=$(date -u -Is)"

ssh -i "$CLAVE" -o StrictHostKeyChecking=no vagrant@"$OBJETIVO" \
  "sed -i '/ctrl01-tfm\$/d' ~/.ssh/authorized_keys"
ssh-keygen -R "$OBJETIVO" > /dev/null 2>&1 || true
