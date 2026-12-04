#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

IFACE="eth2"
ZEEK="/opt/zeek"
OSSEC="/var/ossec/etc/ossec.conf"
CONFIG="/vagrant/provision/config"
REPO="https://download.opensuse.org/repositories/security:/zeek/Debian_Testing"

# El paquete zeek de Kali (5.1.1) exige libc6 < 2.38 y no se puede instalar.
# Se usa el repositorio oficial, limitado a los paquetes de Zeek: el resto de
# orígenes queda con prioridad 100 y no sustituye bibliotecas del sistema.
curl -fsSL "${REPO}/Release.key" | gpg --dearmor --yes -o /usr/share/keyrings/zeek-obs.gpg
echo "deb [signed-by=/usr/share/keyrings/zeek-obs.gpg] ${REPO}/ /" > /etc/apt/sources.list.d/zeek-obs.list
cp "${CONFIG}/zeek-obs.pref" /etc/apt/preferences.d/zeek-obs

apt-get update
apt-get install -y zeek

# Sensor único sobre la red de objetivos.
cat > "${ZEEK}/etc/node.cfg" <<NODE
[zeek]
type=standalone
host=localhost
interface=${IFACE}
NODE
echo "10.10.10.0/24 Red de objetivos" > "${ZEEK}/etc/networks.cfg"

# Sin rotación: mover los logs cada hora haría perder el hilo a Wazuh.
if grep -q '^LogRotationInterval' "${ZEEK}/etc/zeekctl.cfg"; then
  sed -i 's/^LogRotationInterval.*/LogRotationInterval = 0/' "${ZEEK}/etc/zeekctl.cfg"
else
  echo 'LogRotationInterval = 0' >> "${ZEEK}/etc/zeekctl.cfg"
fi

# Salida JSON (idempotente).
SITE="${ZEEK}/share/zeek/site/local.zeek"
grep -q 'tuning/json-logs' "$SITE" || cat "${CONFIG}/local.zeek" >> "$SITE"

# zeekctl deploy no sobrevive a un reinicio: se arranca con systemd.
cp "${CONFIG}/zeek.service" /etc/systemd/system/zeek.service
systemctl daemon-reload
systemctl enable zeek
systemctl restart zeek

# Ingesta en Wazuh (idempotente).
if ! grep -q '/opt/zeek/logs/current/dns.log' "$OSSEC"; then
  cat "${CONFIG}/ossec-zeek.snippets.conf" >> "$OSSEC"
fi
systemctl restart wazuh-manager

"${ZEEK}/bin/zeekctl" status
systemctl is-active zeek wazuh-manager
echo "Zeek activo en ${IFACE}; logs JSON ingeridos por Wazuh."
