import pytest

from eval.confusion_matrix import classify, compute, mttd, mttr


def test_classify_attack_detected_is_vp():
    assert classify("attack", True) == "VP"


def test_classify_attack_missed_is_fn():
    assert classify("attack", False) == "FN"


def test_classify_benign_alerted_is_fp():
    assert classify("benign", True) == "FP"


def test_classify_benign_quiet_is_vn():
    assert classify("benign", False) == "VN"


def test_metrics_precision_recall_f1():
    rows = [
        {"kind": "attack", "detected": "1", "t_attack": "2026-11-01T10:00:00+00:00", "t_alert": "2026-11-01T10:00:05+00:00"},
        {"kind": "attack", "detected": "0", "t_attack": "", "t_alert": ""},
        {"kind": "benign", "detected": "1", "t_attack": "", "t_alert": ""},
        {"kind": "benign", "detected": "0", "t_attack": "", "t_alert": ""},
    ]
    m = compute(rows)
    assert (m.vp, m.fn, m.fp, m.vn) == (1, 1, 1, 1)
    assert abs(m.precision() - 0.5) < 1e-9
    assert abs(m.recall() - 0.5) < 1e-9
    assert abs(m.f1() - 0.5) < 1e-9


def test_mttd_averages_detected_attacks():
    rows = [{"kind": "attack", "detected": "1", "t_attack": "2026-11-01T10:00:00+00:00", "t_alert": "2026-11-01T10:00:05+00:00"}]
    assert abs(mttd(rows) - 5.0) < 1e-9


def test_mttd_compares_instants_across_timezones():
    # Ataque anotado en hora del host (-04:00) y alerta de Wazuh en UTC (+0000).
    rows = [{"kind": "attack", "detected": "1", "t_attack": "2026-11-08T23:00:00-04:00", "t_alert": "2026-11-09T03:00:07.500+0000"}]
    assert abs(mttd(rows) - 7.5) < 1e-9


def test_mttd_rejects_timestamps_without_timezone():
    rows = [{"kind": "attack", "detected": "1", "t_attack": "2026-11-01T10:00:00", "t_alert": "2026-11-01T10:00:05+00:00"}]
    with pytest.raises(ValueError, match="zona horaria"):
        mttd(rows)


def _fila(fase, detected):
    return {"fase": fase, "kind": "attack", "detected": detected,
            "t_attack": "2026-11-09T04:00:00+00:00", "t_alert": "2026-11-09T04:00:02+00:00" if detected == "1" else ""}


def test_compute_uses_only_final_phase_by_default():
    rows = [_fila("linea_base", "0"), _fila("final", "1")]
    m = compute(rows)
    assert (m.vp, m.fn) == (1, 0)


def test_compute_can_evaluate_baseline_phase():
    rows = [_fila("linea_base", "0"), _fila("final", "1")]
    m = compute(rows, fase="linea_base")
    assert (m.vp, m.fn) == (0, 1)


def test_mttd_uses_only_final_phase_by_default():
    rows = [_fila("final", "1"), {**_fila("linea_base", "1"), "t_alert": "2026-11-09T04:01:00+00:00"}]
    assert abs(mttd(rows) - 2.0) < 1e-9


def _deteccion(test_id, segundos):
    return {"test_id": test_id, "fase": "final", "kind": "attack", "detected": "1",
            "t_attack": "2026-11-09T07:00:00+00:00", "t_alert": f"2026-11-09T07:00:{segundos:02d}+00:00"}


def test_mttd_excluye_las_pruebas_de_respuesta():
    # T-14 anota en t_alert la contención (MTTR), no la detección (matriz §5C).
    rows = [_deteccion("T-01", 5), _deteccion("T-14", 7)]
    assert abs(mttd(rows) - 5.0) < 1e-9


def test_mttr_promedia_solo_las_pruebas_de_respuesta():
    rows = [_deteccion("T-01", 5), _deteccion("T-14", 7)]
    assert abs(mttr(rows) - 7.0) < 1e-9


def test_main_acepta_una_ruta_de_csv_distinta_a_la_por_defecto(capsys):
    from eval.confusion_matrix import main
    main(["eval/tests/fixtures/resultados-mini.csv"])
    salida = capsys.readouterr().out
    assert "VP=1" in salida
    assert "VN=1" in salida
