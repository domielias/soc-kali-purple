from eval.matriz_deteccion import filas, markdown, reglas_propias


def _fila(test_id, fase, kind, detected, segundos=None, regla="", mitre="", sensor="wazuh"):
    return {"test_id": test_id, "fase": fase, "kind": kind,
            "expected": "alert" if kind == "attack" else "no_alert", "detected": detected,
            "t_attack": "2026-11-09T07:00:00+00:00",
            "t_alert": f"2026-11-09T07:00:{segundos:02d}+00:00" if segundos is not None else "",
            "sensor": sensor, "rule_id": regla, "mitre_id": mitre, "notes": ""}


ROWS = [
    _fila("T-01", "linea_base", "attack", "0", regla="86601", mitre="T1046", sensor="suricata"),
    _fila("T-01", "final", "attack", "1", 2, regla="100101", mitre="T1046", sensor="suricata"),
    _fila("T-14", "linea_base", "attack", "0", regla="100103"),
    _fila("T-14", "final", "attack", "1", 6, regla="100103"),
    _fila("CTRL-02", "linea_base", "benign", "1", 1, regla="92213", sensor="sysmon"),
    _fila("CTRL-02", "final", "benign", "0", sensor="sysmon"),
]


def test_filas_una_por_prueba_en_orden_con_ambas_fases():
    f = filas(ROWS)
    assert [x["test"] for x in f] == ["T-01", "T-14", "CTRL-02"]
    t01 = f[0]
    assert (t01["linea_base"], t01["resultado"], t01["regla"], t01["mitre"]) == ("FN", "VP", "100101", "T1046")
    assert t01["tiempo"] == ("MTTD", 2.0)


def test_filas_t14_mide_mttr_y_los_controles_no_tienen_tiempo():
    f = {x["test"]: x for x in filas(ROWS)}
    assert f["T-14"]["tiempo"] == ("MTTR", 6.0)
    assert (f["CTRL-02"]["linea_base"], f["CTRL-02"]["resultado"]) == ("FP", "VN")
    assert f["CTRL-02"]["tiempo"] is None


def test_markdown_marca_el_origen_de_la_regla():
    tabla = markdown(filas(ROWS[:2]), propias={"100101"})
    assert "| T-01 | T1046 | `100101` (propia) | suricata | FN | **VP** | MTTD 2,0 s |" in tabla


def test_markdown_regla_de_serie_y_control_sin_regla():
    tabla = markdown(filas(ROWS[4:]), propias={"100101"})
    assert "| CTRL-02 | — | — | sysmon | FP | **VN** | — |" in tabla


def test_reglas_propias_lee_los_ids_del_xml(tmp_path):
    xml = tmp_path / "local_rules.xml"
    xml.write_text('<group name="x,">\n  <rule id="100101" level="7">\n  </rule>\n'
                   '  <!-- <rule id="999999"> comentado -->\n  <rule id="100117" level="0"></rule>\n</group>\n')
    assert reglas_propias(str(xml)) == {"100101", "100117"}
