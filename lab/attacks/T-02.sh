#!/usr/bin/env bash
# T-02 (T1595.002): nikto. Vector literal de docs/bitacora.md:929.
set -euo pipefail
source /vagrant-attacks/lib.sh
OBJETIVO="${1:?uso: T-02.sh <ip-victima>}"
guardar_destino "$OBJETIVO"

echo "t_attack=$(date -u -Is)"
nikto -h "http://$OBJETIVO" -maxtime 120s
echo "fin=$(date -u -Is)"
