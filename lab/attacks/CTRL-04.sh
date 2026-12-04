#!/usr/bin/env bash
# CTRL-04: 20 consultas DNS legítimas a 1.1.1.1/8.8.8.8 vía rutas /32
# temporales por el SOC (D-19; evidencias/CTRL/README.md lo describe sin
# script). RECONSTRUIDO. Se ejecuta en victima-linux (víctimas sin
# Internet directo; las rutas enrutan por lab-objetivos vía el SOC).
set -euo pipefail
DOMINIOS=(wikipedia.org debian.org kernel.org python.org github.com)

sudo ip route add 1.1.1.1/32 via 10.10.10.10
sudo ip route add 8.8.8.8/32 via 10.10.10.10
trap 'sudo ip route del 1.1.1.1/32 via 10.10.10.10 2>/dev/null; sudo ip route del 8.8.8.8/32 via 10.10.10.10 2>/dev/null' EXIT

echo "t_attack=$(date -u -Is)"
for i in $(seq 1 20); do
  D="${DOMINIOS[$((i % ${#DOMINIOS[@]}))]}"
  R=$([ $((i % 2)) -eq 0 ] && echo 1.1.1.1 || echo 8.8.8.8)
  dig +time=1 +tries=1 "$D" @"$R" > /dev/null 2>&1 || true
  sleep 3
done
echo "fin=$(date -u -Is)"
