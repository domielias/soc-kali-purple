#!/usr/bin/env bash
# Retira el bloqueo de Active Response (firewall-drop) impuesto por las
# reglas 100103 (T-03/T-14) o 100113 (T-12), para que las pruebas
# siguientes no hereden el corte. Se ejecuta en la VM que aplicó el
# bloqueo: victima-linux para 100103, soc-kali-purple para 100113 (Zeek).
#
# firewall-drop añade reglas nftables (tabla "ip filter", cadenas INPUT y
# FORWARD) con "ip saddr <atacante> drop". El binario de active-response
# espera el JSON original de la alerta por stdin para revertir por su
# cuenta; en vez de reconstruirlo, se borran directamente por handle las
# reglas que coinciden con la IP, que es lo que ese binario hace por
# dentro (confirmado leyendo sus cadenas de texto: "iptables INPUT -s -j
# DROP", "FORWARD").
set -euo pipefail
ATACANTE="${1:-10.10.10.100}"

borrados=0
for chain in INPUT FORWARD; do
  while true; do
    handle=$( (sudo nft -a list chain ip filter "$chain" 2>/dev/null \
      | grep "ip saddr $ATACANTE" | grep -oP 'handle \K[0-9]+' | head -1) || true)
    [ -z "$handle" ] && break
    sudo nft delete rule ip filter "$chain" handle "$handle"
    borrados=$((borrados + 1))
  done
done
echo "bloqueo retirado: $borrados regla(s) de $ATACANTE eliminadas (0 si no había ninguna)"
