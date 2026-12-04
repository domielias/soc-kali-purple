import pytest
from eval.criterios import CRITERIOS, clasifica_evento


def test_todas_las_pruebas_del_catalogo_tienen_criterio():
    esperadas = [f"T-{n:02d}" for n in range(1, 15)] + [f"CTRL-{n:02d}" for n in range(1, 5)]
    assert set(esperadas) == set(CRITERIOS)


def test_t01_detecta_por_su_regla_propia():
    assert clasifica_evento("T-01", "100101", 7) is True


def test_t01_no_detecta_regla_de_ruido_no_relacionada():
    assert clasifica_evento("T-01", "92213", 15) is False


def test_t02_detecta_por_la_regla_de_serie_sin_regla_propia():
    # T-02 no tiene regla propia (31151 ya cumple el criterio, spec plan Task 12).
    assert clasifica_evento("T-02", "31151", 10) is True


def test_benigno_no_cuenta_alerta_por_debajo_del_nivel_minimo():
    # D-19: nivel < 7 es telemetría, no cuenta como FP.
    assert clasifica_evento("CTRL-01", "5715", 3) is False


def test_benigno_cuenta_regla_del_catalogo_aunque_el_nivel_sea_bajo():
    # CTRL-02 línea base: 92213 es nivel 15 (sí cuenta); pero una regla afinada
    # de nivel 0 del catálogo (100117) nunca debe contar como FP.
    assert clasifica_evento("CTRL-02", "92213", 15) is True
    assert clasifica_evento("CTRL-02", "100117", 0) is False


def test_t14_usa_modo_respuesta_sin_lista_de_reglas():
    assert CRITERIOS["T-14"]["modo"] == "respuesta"
    assert CRITERIOS["T-14"]["regla_disparadora"] == "100103"


def test_ruido_de_operador_nunca_cuenta_benigno_ni_ataque():
    # Alertas de sesiones vagrant ssh/winrm del operador (evidencias/CTRL/README.md,
    # "Ruido del operador"): nivel bajo, no son del catálogo.
    for regla, nivel in [("5715", 3), ("5501", 3), ("67028", 6), ("60137", 3)]:
        assert clasifica_evento("CTRL-01", regla, nivel) is False
        assert clasifica_evento("T-01", regla, nivel) is False
