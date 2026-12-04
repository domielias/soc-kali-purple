#!/usr/bin/env python3
"""Resumen de alertas de una prueba (Fase 3).

Se ejecuta dentro del SOC (necesita leer los logs como root):

    vagrant ssh -c 'sudo python3 /vagrant/herramientas/resumen-alertas.py DESDE [HASTA] [--regla ID] [--json FICHERO]'

DESDE y HASTA son ISO 8601 con zona (p. ej. 2026-11-09T05:15:00+00:00). Muestra:
  - firmas de Suricata (eve.json, event_type=alert) en la ventana;
  - alertas de Wazuh (alerts.json) agrupadas por regla, nivel y técnica MITRE;
  - la primera alerta de la regla indicada (--regla), que da t_alert.
Con --json guarda la primera alerta de esa regla completa, como evidencia.
Con --resumen-json guarda TODAS las alertas de la ventana (regla, nivel,
técnica MITRE, timestamp, descripción) como lista JSON, para que
eval/registrar.py decida VP/FP/VN/FN sin parsear la salida de texto.
"""
import argparse
import json
from collections import Counter
from datetime import datetime

EVE = "/var/log/suricata/eve.json"
ALERTS = "/var/ossec/logs/alerts/alerts.json"


def instante(texto):
    # Wazuh y Suricata escriben la zona como +0000; fromisoformat la acepta.
    t = datetime.fromisoformat(texto)
    if t.tzinfo is None:
        raise SystemExit(f"marca sin zona horaria: {texto}")
    return t


def en_ventana(ruta, desde, hasta):
    with open(ruta, errors="replace") as f:
        for linea in f:
            try:
                e = json.loads(linea)
                t = instante(e["timestamp"])
            except (ValueError, KeyError):
                continue
            if desde <= t and (hasta is None or t <= hasta):
                yield e


def main():
    p = argparse.ArgumentParser()
    p.add_argument("desde")
    p.add_argument("hasta", nargs="?")
    p.add_argument("--regla")
    p.add_argument("--json")
    p.add_argument("--resumen-json")
    args = p.parse_args()
    desde = instante(args.desde)
    hasta = instante(args.hasta) if args.hasta else None

    firmas = Counter(
        (e["alert"]["signature_id"], e["alert"]["signature"])
        for e in en_ventana(EVE, desde, hasta)
        if e.get("event_type") == "alert"
    )
    print(f"suricata_alertas {sum(firmas.values())}")
    for (sid, firma), n in firmas.most_common():
        print(f"  {n:5d}  {sid}  {firma}")

    alertas = list(en_ventana(ALERTS, desde, hasta))
    reglas = Counter(
        (alerta["rule"]["id"], alerta["rule"]["level"],
         ",".join(alerta["rule"].get("mitre", {}).get("id", [])),
         alerta["rule"]["description"][:80])
        for alerta in alertas
    )
    print(f"wazuh_alertas {len(alertas)}")
    for (rid, nivel, mitre, desc), n in reglas.most_common():
        print(f"  {n:5d}  {rid:>6}  n{nivel:<2}  {mitre or '-':<12}  {desc}")

    if args.regla:
        propias = [x for x in alertas if x["rule"]["id"] == args.regla]
        if propias:
            primera = min(propias, key=lambda x: instante(x["timestamp"]))
            print(f"primera_{args.regla} {primera['timestamp']} total {len(propias)}")
            if args.json:
                with open(args.json, "w") as f:
                    json.dump(primera, f, indent=1, ensure_ascii=False)
        else:
            print(f"primera_{args.regla} ninguna")

    if args.resumen_json:
        resumen = [
            {
                "rule_id": alerta["rule"]["id"],
                "nivel": alerta["rule"]["level"],
                "mitre_id": ",".join(alerta["rule"].get("mitre", {}).get("id", [])),
                "timestamp": alerta["timestamp"],
                "descripcion": alerta["rule"]["description"][:120],
            }
            for alerta in alertas
        ]
        with open(args.resumen_json, "w") as f:
            json.dump(resumen, f, ensure_ascii=False)


if __name__ == "__main__":
    main()
