"""Decide VP/FP/VN/FN por prueba (eval.criterios) y arma la fila de
eval/resultados.csv (esquema en eval/schema.md), a partir del resumen de
alertas de una ventana. No se conecta a ninguna VM: eso lo hace el CLI
más abajo, llamando a resumen-alertas.py por SSH.
"""
import argparse
import csv
import json
import os
from datetime import datetime

from eval.criterios import CRITERIOS, clasifica_evento


def _con_zona(marca: str) -> str:
    t = datetime.fromisoformat(marca)
    if t.tzinfo is None:
        raise SystemExit(f"marca sin zona horaria: {marca}")
    return marca


def decide_fila(test_id: str, fase: str, t_attack: str, alertas: list[dict],
                 t_alert: str | None = None, sensor: str = "wazuh") -> dict:
    t_attack = _con_zona(t_attack)
    criterio = CRITERIOS[test_id]
    kind = criterio["kind"]
    expected = "alert" if kind == "attack" else "no_alert"

    if criterio.get("modo") == "respuesta":
        detected = "1" if t_alert else "0"
        return {
            "test_id": test_id, "fase": fase, "kind": kind, "expected": expected,
            "detected": detected, "t_attack": t_attack, "t_alert": t_alert or "",
            "sensor": sensor, "rule_id": criterio["regla_disparadora"] if t_alert else "",
            "mitre_id": criterio["mitre_id"], "notes": "RESPUESTA (MTTR, no MTTD)",
        }

    # El margen de la ventana (t_attack - 5s en lab/run.sh, por el desfase
    # de reloj real de la Task 7) no debe hacer que una alerta de ruido
    # ANTERIOR a t_attack "gane" sobre la alerta real posterior (MTTD
    # negativo). Se prefiere la primera que cumple el criterio en
    # t_attack o después; solo se usa una anterior si no hay ninguna
    # posterior (el caso legítimo de desfase de reloj).
    t_attack_dt = datetime.fromisoformat(t_attack)
    candidatas = [a for a in alertas if clasifica_evento(test_id, a["rule_id"], a["nivel"])]
    posteriores = [a for a in candidatas if datetime.fromisoformat(a["timestamp"]) >= t_attack_dt]
    anteriores = [a for a in candidatas if datetime.fromisoformat(a["timestamp"]) < t_attack_dt]
    if posteriores:
        ganadora = min(posteriores, key=lambda a: a["timestamp"])
    elif anteriores:
        ganadora = max(anteriores, key=lambda a: a["timestamp"])
    else:
        ganadora = None

    if ganadora is None:
        return {
            "test_id": test_id, "fase": fase, "kind": kind, "expected": expected,
            "detected": "0", "t_attack": t_attack, "t_alert": "", "sensor": sensor,
            "rule_id": "", "mitre_id": "", "notes": "",
        }

    return {
        "test_id": test_id, "fase": fase, "kind": kind, "expected": expected,
        "detected": "1", "t_attack": t_attack, "t_alert": ganadora["timestamp"],
        "sensor": sensor, "rule_id": ganadora["rule_id"],
        "mitre_id": ganadora["mitre_id"] or criterio["mitre_id"], "notes": "",
    }


def _main():
    p = argparse.ArgumentParser()
    p.add_argument("test_id")
    p.add_argument("fase")
    p.add_argument("t_attack")
    p.add_argument("--resumen-json", required=True, help="salida de resumen-alertas.py --resumen-json, o '-' sin alertas")
    p.add_argument("--csv", required=True)
    p.add_argument("--sensor", default="wazuh")
    p.add_argument("--t-alert", help="para --modo respuesta (T-14)")
    args = p.parse_args()

    alertas = json.loads(open(args.resumen_json).read()) if args.resumen_json != "-" else []
    fila = decide_fila(args.test_id, args.fase, args.t_attack, alertas,
                        t_alert=args.t_alert, sensor=args.sensor)

    columnas = ["test_id", "fase", "kind", "expected", "detected", "t_attack",
                "t_alert", "sensor", "rule_id", "mitre_id", "notes"]
    nuevo = not os.path.exists(args.csv)
    with open(args.csv, "a", newline="") as f:
        w = csv.DictWriter(f, fieldnames=columnas)
        if nuevo:
            w.writeheader()
        w.writerow(fila)
    print(f"{fila['test_id']} {fila['fase']}: detected={fila['detected']} rule_id={fila['rule_id']}")


if __name__ == "__main__":
    _main()
