#!/usr/bin/env bash
# T-12 (T1071.004): ráfaga de 120 consultas DNS a subdominios aleatorios.
# RECONSTRUIDO (docs/bitacora.md describe "120 consultas a subdominios
# aleatorios", sin fijar dominio, ritmo ni resolutor). Se resuelve contra el
# propio SOC (10.10.10.10), que sirve DNS/NTP a la red de objetivos, para no
# depender de Internet.
set -euo pipefail
source /vagrant-attacks/lib.sh
RESOLUTOR="${1:-10.10.10.10}"
guardar_destino "$RESOLUTOR"
DOMINIO=$(cat /vagrant-attacks/files/t12-dominios.txt)

echo "t_attack=$(date -u -Is)"
# No hay un resolutor real escuchando en $RESOLUTOR (el SOC solo sirve NTP
# en esa IP): cada dig esperaría su timeout completo (~1 s) si se lanzara en
# serie, sin alcanzar nunca el umbral de la regla 100113 (40 consultas/20s).
# Se lanzan en paralelo (Zeek observa los paquetes salientes, no necesita
# que haya respuesta) y se espera a que termine el lote.
for i in $(seq 1 120); do
  (
    SUB=$(head -c256 /dev/urandom | tr -dc 'a-z0-9' | head -c12)
    dig +time=1 +tries=1 "${SUB}.${DOMINIO}" @"$RESOLUTOR" > /dev/null 2>&1 || true
  ) &
  # Limita la concurrencia para no agotar descriptores/puertos de golpe.
  if (( i % 20 == 0 )); then wait; fi
done
wait
echo "fin=$(date -u -Is)"
