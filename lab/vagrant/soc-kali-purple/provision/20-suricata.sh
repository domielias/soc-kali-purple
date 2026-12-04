#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

IFACE="eth2"
# Solo los activos defendidos. El rango por defecto (10.0.0.0/8) incluiría al
# atacante, y las firmas $EXTERNAL_NET -> $HOME_NET no se dispararían.
HOME_NET="[10.10.10.10/32,10.10.10.21/32,10.10.10.22/32]"
YAML="/etc/suricata/suricata.yaml"
OSSEC="/var/ossec/etc/ossec.conf"

apt-get update
apt-get install -y suricata suricata-update

# Cambios acotados: el fichero tiene más líneas "interface:" de otros modos.
sed -i "/^af-packet:/,/^[a-z]/ s/^  - interface: .*/  - interface: ${IFACE}/" "$YAML"
sed -i -E "s|^( *HOME_NET:).*|\1 \"${HOME_NET}\"|" "$YAML"
sed -i "s/^\( *community-id:\) false/\1 true/" "$YAML"
# Los eventos stats de eve.json superan los 256 campos del decoder JSON de Wazuh y
# llenan ossec.log de errores. Los contadores siguen disponibles en stats.log.
sed -i '/^        - stats:/,/^        # bi-directional flows/{/bi-directional/!d}' "$YAML"

# DVWA repite Set-Cookie: PHPSESSID en todas sus respuestas y la firma 2221036
# salta con cualquier página, también en los controles benignos. Se suprime solo
# para respuestas de la víctima Linux; sigue activa para el resto de la red.
THRESHOLD="/etc/suricata/threshold.config"
sed -i "s|^# *threshold-file: .*|threshold-file: ${THRESHOLD}|" "$YAML"
SUPRESION="suppress gen_id 1, sig_id 2221036, track by_src, ip 10.10.10.22"
grep -qxF "$SUPRESION" "$THRESHOLD" || echo "$SUPRESION" >> "$THRESHOLD"

# GRO fusiona paquetes antes de la captura y distorsiona lo que ve el sensor.
nmcli connection modify objetivos ethtool.feature-gro off
nmcli connection up objetivos

suricata-update --no-reload
suricata -T -c "$YAML"

systemctl enable suricata
systemctl restart suricata

# Ingesta en Wazuh (idempotente).
if ! grep -q '/var/log/suricata/eve.json' "$OSSEC"; then
  cat /vagrant/provision/config/ossec-manager.snippets.conf >> "$OSSEC"
fi
systemctl restart wazuh-manager

systemctl is-active suricata wazuh-manager
echo "Suricata activo en ${IFACE}; eve.json ingerido por Wazuh."
