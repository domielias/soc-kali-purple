#!/usr/bin/env bash
# T-14 (respuesta): mide la contención de Active Response tras T-03.
# Requiere: T-03.sh ya ejecutado y active-response ya desplegado (lo está
# desde la Fase 3 original). No es un vector nuevo: comprueba, cada 0,5 s
# hasta 30 s, que el atacante pierde conectividad con la víctima, e
# imprime t_alert en cuanto lo detecta.
set -euo pipefail
OBJETIVO="${1:?uso: T-14.sh <ip-victima>}"

for i in $(seq 1 60); do
  if ! ping -c1 -W1 "$OBJETIVO" > /dev/null 2>&1; then
    echo "t_alert=$(date -u -Is)"
    echo "contencion_confirmada en intento $i"
    exit 0
  fi
  sleep 0.5
done
echo "contencion_NO_confirmada en 30s" >&2
exit 1
