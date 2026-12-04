#!/usr/bin/env bash
# Paneles del TFM en el dashboard de Wazuh (Task 27): importa los objetos guardados de
# config/paneles-tfm.ndjson (búsqueda, 3 visualizaciones y el dashboard «TFM · Matriz de
# detección») en el tenant por defecto, que es el global (`default_tenant` vacío; con la
# cabecera `securitytenant: global` el import se rechaza). Idempotente: sobrescribe por id.
set -euo pipefail

FICHERO=/vagrant/provision/config/paneles-tfm.ndjson

P=$(tar -O -xf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt \
  | grep -A1 "indexer_username: .admin." | sed -n "s/.*indexer_password: .\(.*\)./\1/p")

# En una instalación nueva (sin ninguna alerta indexada todavía) no existe el
# saved object "index-pattern" de wazuh-alerts-*, y el import de los paneles
# fallaba con "missing_references" (el ndjson no lo incluye: lo da por
# existente, porque normalmente el propio dashboard de Wazuh lo crea al
# abrirse por primera vez). Se crea aquí, idempotente (POST simple; si ya
# existe, responde 409 y se ignora), para que el import funcione también en
# una reconstrucción desde cero (hallazgo del 2026-11-16).
curl -sk -u "admin:${P}" -H "osd-xsrf: true" -H "Content-Type: application/json" \
  -X POST "https://127.0.0.1/api/saved_objects/index-pattern/wazuh-alerts-*" \
  -d '{"attributes": {"title": "wazuh-alerts-*", "timeFieldName": "timestamp"}}' \
  >/dev/null

R=$(curl -sk -u "admin:${P}" -H "osd-xsrf: true" \
  -X POST "https://127.0.0.1/api/saved_objects/_import?overwrite=true" \
  --form "file=@${FICHERO}")

if ! grep -q '"success":true' <<<"$R"; then
  echo "Importación de paneles fallida: $R" >&2
  exit 1
fi
echo "Paneles del TFM importados ($(grep -o '"successCount":[0-9]*' <<<"$R"))."
