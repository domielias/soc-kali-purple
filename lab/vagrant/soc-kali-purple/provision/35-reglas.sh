#!/usr/bin/env bash
set -euo pipefail

# Reglas propias de Wazuh (Fase 3). El fichero versionado es la única fuente: se
# copia, se valida y se reinicia el manager. Idempotente.
#   vagrant provision --provision-with reglas

ORIGEN="/vagrant/provision/config/local_rules.xml"
DESTINO="/var/ossec/etc/rules/local_rules.xml"
MODO="${RULES_MODE:-final}"

if [ "$MODO" = "baseline" ]; then
  # Línea base (spec de diseño §4.3): solo las reglas de serie de Wazuh/Suricata,
  # sin el catálogo propio ni el index template de Zeek. No se usa $ORIGEN.
  # Wazuh exige al menos un <group> con una regla (un fichero vacío o un
  # <group> sin reglas son errores de configuración de wazuh-analysisd).
  # 100199 es un marcador inerte (nivel 0, no matchea nada real): "sin
  # reglas propias" se refiere a las 14 del catálogo (T-01..T-14), no a la
  # ausencia total de un <group> válido.
  cat > "$DESTINO" << 'XML'
<!-- Línea base (RULES_MODE=baseline): sin reglas propias del catálogo. Ver docs/superpowers/specs/2026-11-15-orquestador-pruebas-soc-design.md §4.3. -->
<group name="baseline,">
  <rule id="100199" level="0">
    <if_sid>0</if_sid>
    <description>Marcador inerte de modo baseline (sin reglas propias del catálogo T-01..T-14)</description>
  </rule>
</group>
XML
  chown wazuh:wazuh "$DESTINO"; chmod 660 "$DESTINO"
  /var/ossec/bin/wazuh-analysisd -t
  systemctl restart wazuh-manager
  systemctl is-active wazuh-manager
  echo "Modo baseline: reglas propias NO desplegadas (RULES_MODE=baseline)."
  exit 0
fi

install -o wazuh -g wazuh -m 660 "$ORIGEN" "$DESTINO"

# analysisd -t valida la configuración y las reglas sin arrancar el servicio.
/var/ossec/bin/wazuh-analysisd -t

systemctl restart wazuh-manager
systemctl is-active wazuh-manager
echo "Reglas propias desplegadas: $(grep -c '<rule id=' "$DESTINO") reglas."

# Las reglas propias sobre logs de Zeek (T-12, T-13) producen alertas con las claves
# id.orig_h/id.resp_h de Zeek, que Wazuh anida en un objeto data.id. El índice mapea
# data.id como keyword y rechaza el documento (mapper_parsing_exception): la alerta queda
# en alerts.json pero no llega al dashboard. Este index template deja data.id como objeto
# sin indexar. Afecta a los índices que se creen a partir de ahora (uno diario).
TARF="/root/wazuh-install-files.tar"
if [ -f "$TARF" ]; then
  PASS="$(tar -O -xf "$TARF" wazuh-install-files/wazuh-passwords.txt \
    | grep -A1 'indexer_username: .admin.' | sed -n "s/.*indexer_password: .\(.*\)./\1/p")"
  if [ -n "$PASS" ]; then
    curl -sk -u "admin:${PASS}" -X PUT \
      "https://127.0.0.1:9200/_index_template/wazuh-zeek-dataid-fix" \
      -H "Content-Type: application/json" -d '{
        "index_patterns": ["wazuh-alerts-4.x-*", "wazuh-archives-4.x-*"],
        "priority": 500,
        "template": {"mappings": {"properties": {"data": {"properties": {
          "id": {"type": "object", "enabled": false}}}}}}
      }' >/dev/null && echo "Index template data.id (Zeek) aplicado."
  fi
fi
