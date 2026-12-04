"""Criterio de detección por prueba (mismo criterio humano que D-19 y el
esquema de eval/schema.md), usado por eval/registrar.py para decidir
`detected` sin intervención manual.
"""

# Umbral de D-19: una alerta de nivel >= 7 (el mínimo de las reglas que
# detectan el catálogo) cuenta; por debajo es telemetría normal.
NIVEL_MINIMO_POR_DEFECTO = 7

CRITERIOS = {
    "T-01": {"kind": "attack", "mitre_id": "T1046", "reglas": ["100101"]},
    "T-02": {"kind": "attack", "mitre_id": "T1595.002", "reglas": ["31151"]},
    "T-03": {"kind": "attack", "mitre_id": "T1110.001", "reglas": ["100103"]},
    "T-04": {"kind": "attack", "mitre_id": "T1190", "reglas": ["100104"]},
    "T-05": {"kind": "attack", "mitre_id": "T1059.004", "reglas": ["100105"]},
    "T-06": {"kind": "attack", "mitre_id": "T1059.001", "reglas": ["92057"]},
    "T-07": {"kind": "attack", "mitre_id": "T1053.003", "reglas": ["100107"]},
    "T-08": {"kind": "attack", "mitre_id": "T1562.001", "reglas": ["100108", "100109"]},
    "T-09": {"kind": "attack", "mitre_id": "T1003.001", "reglas": ["100115"]},
    "T-10": {"kind": "attack", "mitre_id": "T1003.008", "reglas": ["100111"]},
    "T-11": {"kind": "attack", "mitre_id": "T1021.002", "reglas": ["92650"]},
    "T-12": {"kind": "attack", "mitre_id": "T1071.004", "reglas": ["100113"]},
    "T-13": {"kind": "attack", "mitre_id": "T1041", "reglas": ["100114"]},
    "T-14": {"kind": "attack", "mitre_id": "", "modo": "respuesta", "regla_disparadora": "100103"},
    "CTRL-01": {"kind": "benign", "mitre_id": ""},
    "CTRL-02": {"kind": "benign", "mitre_id": "", "reglas_catalogo": ["92213", "100117"]},
    "CTRL-03": {"kind": "benign", "mitre_id": ""},
    "CTRL-04": {"kind": "benign", "mitre_id": "", "reglas_catalogo": ["100113"]},
}

# CTRL-02 es un caso particular: 92213 cuenta como FP aunque esté en la lista
# "de catálogo", porque es la regla de serie cuyo FP se está midiendo; 100117
# (la regla que lo afina a nivel 0) nunca cuenta. Se trata explícitamente en
# clasifica_evento en vez de forzarlo en la tabla de arriba.
_NUNCA_CUENTA = {"100117"}


def clasifica_evento(test_id: str, regla_id: str, nivel: int) -> bool:
    """True si esta alerta, para esta prueba, cuenta como 'detectado'."""
    criterio = CRITERIOS[test_id]
    if regla_id in _NUNCA_CUENTA:
        return False

    if criterio["kind"] == "attack":
        if criterio.get("modo") == "respuesta":
            return False  # T-14 no se decide por una regla; ver registrar.py.
        return regla_id in criterio["reglas"]

    # benigno: regla del catálogo (de esta prueba) cuenta siempre; cualquier
    # otra alerta solo cuenta si supera el nivel mínimo (D-19).
    if regla_id in criterio.get("reglas_catalogo", []):
        return True
    return nivel >= NIVEL_MINIMO_POR_DEFECTO
