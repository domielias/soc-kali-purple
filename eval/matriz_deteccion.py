"""Matriz de detección (Task 27): una fila por prueba a partir de eval/resultados.csv.

    python3 -m eval.matriz_deteccion

Imprime en Markdown la tabla de los ataques (T-01…T-14) y la de los controles benignos,
con la regla de la fase final, su origen (propia de local_rules.xml o de serie de Wazuh),
el resultado de la línea base y el final, y el MTTD (o el MTTR en las pruebas de respuesta).
"""
import re

from eval.confusion_matrix import RESPUESTA, _instant, _is_detected, classify, load

REGLAS = "lab/vagrant/soc-kali-purple/provision/config/local_rules.xml"


def reglas_propias(path: str = REGLAS) -> set:
    with open(path) as f:
        xml = re.sub(r"<!--.*?-->", "", f.read(), flags=re.S)
    return set(re.findall(r'<rule\s+id="(\d+)"', xml))


def _tiempo(row):
    if not (row["kind"] == "attack" and _is_detected(row["detected"]) and row.get("t_alert")):
        return None
    segundos = (_instant(row["t_alert"]) - _instant(row["t_attack"])).total_seconds()
    return ("MTTR" if row["test_id"] in RESPUESTA else "MTTD", segundos)


def filas(rows):
    por_test = {}
    for row in rows:
        por_test.setdefault(row["test_id"], {})[row.get("fase") or "final"] = row
    resultado = []
    for test, fases in por_test.items():
        final = fases["final"]
        base = fases.get("linea_base")
        resultado.append({
            "test": test,
            "kind": final["kind"],
            "mitre": final.get("mitre_id", ""),
            "regla": final.get("rule_id", ""),
            "sensor": final.get("sensor", ""),
            "linea_base": classify(base["kind"], _is_detected(base["detected"])) if base else "",
            "resultado": classify(final["kind"], _is_detected(final["detected"])),
            "tiempo": _tiempo(final),
        })
    return resultado


def _celda_regla(regla, propias):
    if not regla:
        return "—"
    return f"`{regla}` ({'propia' if regla in propias else 'serie'})"


def _celda_tiempo(tiempo):
    if tiempo is None:
        return "—"
    tipo, segundos = tiempo
    return f"{tipo} {segundos:.1f} s".replace(".", ",")


def markdown(filas_, propias) -> str:
    lineas = ["| Test | Técnica MITRE | Regla | Sensor | Línea base | Resultado | Tiempo |",
              "|------|---------------|-------|--------|------------|-----------|--------|"]
    for f in filas_:
        lineas.append(f"| {f['test']} | {f['mitre'] or '—'} | {_celda_regla(f['regla'], propias)} | "
                      f"{f['sensor']} | {f['linea_base'] or '—'} | **{f['resultado']}** | "
                      f"{_celda_tiempo(f['tiempo'])} |")
    return "\n".join(lineas)


if __name__ == "__main__":
    todas = filas(load("eval/resultados.csv"))
    propias = reglas_propias()
    print("### Pruebas de ataque\n")
    print(markdown([f for f in todas if f["kind"] == "attack"], propias))
    print("\n### Controles benignos\n")
    print(markdown([f for f in todas if f["kind"] == "benign"], propias))
