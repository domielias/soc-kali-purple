#!/usr/bin/env bash
set -euo pipefail

# Wazuh all-in-one (manager + indexer + dashboard) en un solo nodo.
# Rama fijada: la ruta genérica packages.wazuh.com/4.x/ devuelve 403.
# Kali no está en la lista de sistemas recomendados por Wazuh: el instalador
# lo detecta como Debian, avisa y continúa.
WAZUH_BRANCH="4.14"

cd /root

if systemctl is-active --quiet wazuh-manager; then
  echo "Wazuh ya instalado y activo; se omite."
  exit 0
fi

# -f: un error HTTP aborta, en vez de guardar el cuerpo del error como script.
curl -fsSLO "https://packages.wazuh.com/${WAZUH_BRANCH}/wazuh-install.sh"

# La salida incluye la contraseña de admin; queda solo dentro de la VM.
bash ./wazuh-install.sh -a | tee /root/wazuh-credentials.txt
chmod 600 /root/wazuh-credentials.txt
echo "Wazuh all-in-one instalado. Dashboard: https://192.168.56.10"
