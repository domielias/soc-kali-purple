#!/usr/bin/env bash
# Datos de los paneles «TFM · Matriz de detección» (Task 27) consultando el indexer, sin
# imprimir la clave. Mismas consultas que las visualizaciones de config/paneles-tfm.ndjson:
#   1. técnicas MITRE con nivel >= 7, por regla;  2. reglas propias 1001xx;  3. alertas por nivel.
# Dentro del SOC:
#   vagrant ssh -c 'sudo bash /vagrant/herramientas/resumen-paneles.sh DESDE [HASTA]'
# DESDE y HASTA en ISO 8601 con zona (HASTA por defecto: ahora).
set -euo pipefail
DESDE="$1"; HASTA="${2:-now}"

P=$(tar -O -xf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt \
  | grep -A1 "indexer_username: .admin." | sed -n "s/.*indexer_password: .\(.*\)./\1/p")

consulta() {  # $1 = filtro adicional (JSON), $2 = aggs (JSON)
  curl -sk -u "admin:${P}" -H "Content-Type: application/json" \
    "https://127.0.0.1:9200/wazuh-alerts-*/_search" -d "{\"size\":0,
     \"query\":{\"bool\":{\"filter\":[{\"range\":{\"timestamp\":{\"gte\":\"${DESDE}\",\"lte\":\"${HASTA}\"}}}$1]}},
     \"aggs\":$2}"
}

echo "## Técnicas MITRE detectadas (nivel >= 7)"
consulta ',{"exists":{"field":"rule.mitre.id"}},{"range":{"rule.level":{"gte":7}}}' \
  '{"t":{"terms":{"field":"rule.mitre.id","size":40},"aggs":{"r":{"terms":{"field":"rule.id","size":10}}}}}' \
  | python3 -c 'import sys,json
for b in json.load(sys.stdin)["aggregations"]["t"]["buckets"]:
    k, n = b["key"], b["doc_count"]
    reglas = ", ".join(r["key"] + "(" + str(r["doc_count"]) + ")" for r in b["r"]["buckets"])
    print(f"  {k:<12} {n:6d}  reglas: {reglas}")'

echo "## Reglas propias (1001xx)"
consulta ',{"range":{"rule.id":{"gte":"100100","lte":"100199"}}}' \
  '{"r":{"terms":{"field":"rule.id","size":40,"order":{"_key":"asc"}},"aggs":{"m":{"terms":{"field":"rule.mitre.id","size":5}}}}}' \
  | python3 -c 'import sys,json
for b in json.load(sys.stdin)["aggregations"]["r"]["buckets"]:
    k, n = b["key"], b["doc_count"]
    mitre = ",".join(m["key"] for m in b["m"]["buckets"])
    print(f"  {k}  {n:6d}  {mitre}")'

echo "## Alertas por nivel"
consulta '' '{"n":{"terms":{"field":"rule.level","size":16,"order":{"_key":"asc"}}}}' \
  | python3 -c 'import sys,json
for b in json.load(sys.stdin)["aggregations"]["n"]["buckets"]:
    k, n = b["key"], b["doc_count"]
    print(f"  nivel {k:>2}  {n:7d}")'
