#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# Hora común del laboratorio. El MTTD resta la hora del ataque (atacante o
# víctima) a la de la alerta (SOC), así que todos los relojes deben coincidir.
# El SOC es el único con salida a Internet: se sincroniza con el pool público
# y sirve NTP a la red de gestión (víctimas) y a la de objetivos (atacante).
# Todas las VMs usan UTC para que las marcas de tiempo sean comparables.

timedatectl set-timezone UTC

# chrony sustituye a systemd-timesyncd, que solo es cliente.
command -v chronyd >/dev/null || { apt-get update; apt-get install -y chrony; }

cat >/etc/chrony/conf.d/laboratorio.conf <<'CONF'
allow 192.168.56.0/24
allow 10.10.10.0/24
# Si se pierde Internet, el SOC sigue siendo la referencia del laboratorio.
local stratum 10
CONF

systemctl enable chrony
systemctl restart chrony

# Los servicios ya arrancados conservan la zona anterior en sus logs.
for s in wazuh-manager suricata; do
  if systemctl is-active --quiet "$s"; then systemctl restart "$s"; fi
done

chronyc -n sources
echo "Hora: UTC; chrony sirve NTP a 192.168.56.0/24 y 10.10.10.0/24."
