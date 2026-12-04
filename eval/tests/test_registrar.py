import json
from pathlib import Path

import pytest

from eval.registrar import decide_fila

FIXTURES = Path(__file__).parent / "fixtures"


def _cargar(nombre):
    return json.loads((FIXTURES / nombre).read_text())


def test_vp_toma_la_regla_del_criterio_e_ignora_el_ruido():
    fila = decide_fila("T-01", "final", "2026-11-09T04:36:25+00:00", _cargar("alertas-t01-final.json"))
    assert fila["detected"] == "1"
    assert fila["rule_id"] == "100101"
    assert fila["mitre_id"] == "T1046"
    assert fila["t_alert"] == "2026-11-09T04:36:26.175+0000"
    assert fila["kind"] == "attack"
    assert fila["expected"] == "alert"


def test_fn_cuando_ninguna_alerta_cumple_el_criterio():
    alertas = [{"rule_id": "86601", "nivel": 3, "mitre_id": "", "timestamp": "2026-11-09T04:25:33+00:00", "descripcion": "x"}]
    fila = decide_fila("T-01", "linea_base", "2026-11-09T04:25:32+00:00", alertas)
    assert fila["detected"] == "0"
    assert fila["rule_id"] == ""
    assert fila["t_alert"] == ""


def test_fp_benigno_por_regla_del_catalogo():
    alertas = [{"rule_id": "92213", "nivel": 15, "mitre_id": "T1105", "timestamp": "2026-11-09T07:53:53.406+0000", "descripcion": "x"}]
    fila = decide_fila("CTRL-02", "linea_base", "2026-11-09T07:53:52+00:00", alertas)
    assert fila["detected"] == "1"
    assert fila["kind"] == "benign"
    assert fila["expected"] == "no_alert"


def test_vn_benigno_sin_alertas_relevantes():
    alertas = [{"rule_id": "5715", "nivel": 3, "mitre_id": "", "timestamp": "2026-11-09T07:51:32+00:00", "descripcion": "x"}]
    fila = decide_fila("CTRL-01", "final", "2026-11-09T07:51:31+00:00", alertas)
    assert fila["detected"] == "0"


def test_modo_respuesta_t14_no_busca_regla_usa_t_alert_dado():
    fila = decide_fila("T-14", "final", "2026-11-09T07:17:17+00:00", [], t_alert="2026-11-09T07:17:23.833+0000")
    assert fila["detected"] == "1"
    assert fila["t_alert"] == "2026-11-09T07:17:23.833+0000"


def test_rechaza_t_attack_sin_zona_horaria():
    with pytest.raises(SystemExit):
        decide_fila("T-01", "final", "2026-11-09T04:36:25", [])


def test_prefiere_una_alerta_posterior_a_t_attack_sobre_una_anterior():
    # Hallazgo de la revisión final (2026-11-16): el margen de la ventana
    # (t_attack - 5s, por el desfase de reloj de la Task 7) no debe hacer
    # que una alerta de RUIDO anterior a t_attack "gane" sobre la alerta
    # real posterior, lo que daría un MTTD negativo.
    alertas = [
        {"rule_id": "100101", "nivel": 7, "mitre_id": "T1046", "timestamp": "2026-11-09T04:36:23.000+0000", "descripcion": "ruido previo"},
        {"rule_id": "100101", "nivel": 7, "mitre_id": "T1046", "timestamp": "2026-11-09T04:36:26.175+0000", "descripcion": "alerta real"},
    ]
    fila = decide_fila("T-01", "final", "2026-11-09T04:36:25+00:00", alertas)
    assert fila["t_alert"] == "2026-11-09T04:36:26.175+0000"


def test_usa_una_alerta_anterior_solo_si_no_hay_ninguna_posterior():
    # El margen existe para el desfase de reloj real (Task 7): si NINGUNA
    # alerta llega después de t_attack, se acepta la más tardía de las
    # anteriores dentro del margen, en vez de declarar FN.
    alertas = [
        {"rule_id": "100101", "nivel": 7, "mitre_id": "T1046", "timestamp": "2026-11-09T04:36:23.000+0000", "descripcion": "x"},
    ]
    fila = decide_fila("T-01", "final", "2026-11-09T04:36:25+00:00", alertas)
    assert fila["detected"] == "1"
    assert fila["t_alert"] == "2026-11-09T04:36:23.000+0000"
