#!/usr/bin/env bash
# Alertas de una regla en el indexer (lo que muestra el dashboard), sin imprimir la clave.
# Dentro del SOC:
#   vagrant ssh -c 'sudo bash /vagrant/herramientas/consulta-indexer.sh REGLA DESDE [TAMAÑO]'
# DESDE en ISO 8601 con zona. Devuelve el total y las primeras alertas por orden de llegada.
set -euo pipefail
REGLA="$1"; DESDE="$2"; TAM="${3:-5}"

P=$(tar -O -xf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt \
  | grep -A1 "indexer_username: .admin." | sed -n "s/.*indexer_password: .\(.*\)./\1/p")

Q=$(cat <<JSON
{"size": ${TAM}, "track_total_hits": true, "sort": [{"timestamp": "asc"}],
 "_source": ["timestamp", "agent.name", "rule.id", "rule.level", "rule.description",
             "rule.mitre.id", "rule.mitre.tactic", "data.srcip", "data.src_ip", "data.url",
             "data.id", "data.dest_ip", "data.dest_port", "data.alert.signature",
             "data.win.system.eventID", "data.win.eventdata.image", "data.audit.exe"],
 "query": {"bool": {"filter": [{"term": {"rule.id": "${REGLA}"}},
                                {"range": {"timestamp": {"gte": "${DESDE}"}}}]}}}
JSON
)
curl -sk -u "admin:${P}" -H "Content-Type: application/json" \
  "https://127.0.0.1:9200/wazuh-alerts-*/_search?pretty" -d "$Q"
