#!/usr/bin/env bash
# T-10 (T1003.008): lectura de /etc/shadow. LITERAL (confirmado en
# evidencias/rendimiento/rafaga.sh: "sudo cat /etc/shadow"). Vector local en
# victima-linux: se valida la IP fija de la propia VM.
set -euo pipefail
source /vagrant-attacks/lib.sh
guardar_destino "10.10.10.22"

echo "t_attack=$(date -u -Is)"
sudo cat /etc/shadow > /dev/null
echo "fin=$(date -u -Is)"
