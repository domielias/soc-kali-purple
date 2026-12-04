#!/usr/bin/env bash
# T-01 (T1046): nmap -n -sS -p- -T4. Vector literal de docs/bitacora.md:890
# y evidencias/rendimiento/rafaga.sh (ya probado en la ráfaga de carga).
set -euo pipefail
source /vagrant-attacks/lib.sh
OBJETIVO="${1:?uso: T-01.sh <ip-victima>}"
guardar_destino "$OBJETIVO"

echo "t_attack=$(date -u -Is)"
sudo nmap -n -sS -p- -T4 "$OBJETIVO"
echo "fin=$(date -u -Is)"
