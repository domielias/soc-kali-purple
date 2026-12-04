#!/usr/bin/env bash
set -euo pipefail

# T-14: Active Response (contención automática). Añade el bloque <active-response> a la
# config del manager de forma idempotente y reinicia el servicio. firewall-drop ya está
# definido por defecto; aquí solo se activa el disparador para las reglas de alta severidad.
#   vagrant provision --provision-with active-response

OSSEC="/var/ossec/etc/ossec.conf"
SNIPPET="/vagrant/provision/config/ossec-ar.snippets.conf"

if ! grep -q "100103,100113" "$OSSEC"; then
  cat "$SNIPPET" >> "$OSSEC"
fi

systemctl restart wazuh-manager
systemctl is-active wazuh-manager
echo "Active Response firewall-drop activo para 100103,100113 (timeout 600 s)."
