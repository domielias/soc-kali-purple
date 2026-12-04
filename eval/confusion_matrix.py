import csv
from dataclasses import dataclass
from datetime import datetime

TRUTHY = {"1", "true", "yes", "si", "sí"}


def _is_detected(v) -> bool:
    return str(v).strip().lower() in TRUTHY


def classify(kind: str, detected: bool) -> str:
    if kind == "attack":
        return "VP" if detected else "FN"
    return "FP" if detected else "VN"


@dataclass
class Metrics:
    vp: int = 0
    fp: int = 0
    vn: int = 0
    fn: int = 0

    def precision(self) -> float:
        d = self.vp + self.fp
        return self.vp / d if d else 0.0

    def recall(self) -> float:
        d = self.vp + self.fn
        return self.vp / d if d else 0.0

    def f1(self) -> float:
        p, r = self.precision(), self.recall()
        return 2 * p * r / (p + r) if (p + r) else 0.0


def _de_fase(rows, fase):
    # "linea_base": antes de la regla propia; "final": con ella. Sin columna = final.
    return [r for r in rows if (r.get("fase") or "final") == fase]


def compute(rows, fase: str = "final") -> Metrics:
    m = Metrics()
    for row in _de_fase(rows, fase):
        c = classify(row["kind"], _is_detected(row["detected"])).lower()
        setattr(m, c, getattr(m, c) + 1)
    return m


def _instant(value: str) -> datetime:
    # Las VMs y el host han usado zonas distintas: una marca sin zona es ambigua.
    t = datetime.fromisoformat(value)
    if t.tzinfo is None:
        raise ValueError(f"marca de tiempo sin zona horaria: {value!r}")
    return t


# Pruebas de respuesta: su t_alert es la contención (MTTR), no la detección (matriz §5C).
RESPUESTA = {"T-14"}


def _media_tiempos(rows, fase, respuesta: bool) -> float:
    deltas = []
    for row in _de_fase(rows, fase):
        if (row.get("test_id") in RESPUESTA) != respuesta:
            continue
        if row["kind"] == "attack" and _is_detected(row["detected"]) and row.get("t_alert"):
            t0 = _instant(row["t_attack"])
            t1 = _instant(row["t_alert"])
            deltas.append((t1 - t0).total_seconds())
    return sum(deltas) / len(deltas) if deltas else 0.0


def mttd(rows, fase: str = "final") -> float:
    return _media_tiempos(rows, fase, respuesta=False)


def mttr(rows, fase: str = "final") -> float:
    return _media_tiempos(rows, fase, respuesta=True)


def load(path: str):
    with open(path, newline="") as f:
        return list(csv.DictReader(f))


def main(argv=None):
    import sys
    argv = sys.argv[1:] if argv is None else argv
    ruta = argv[0] if argv else "eval/resultados.csv"
    rows = load(ruta)
    for fase in ("linea_base", "final", "carga"):
        if not _de_fase(rows, fase):
            continue
        m = compute(rows, fase)
        print(f"[{fase}] VP={m.vp} FP={m.fp} VN={m.vn} FN={m.fn}")
        print(f"[{fase}] Precision={m.precision():.3f} Recall={m.recall():.3f} F1={m.f1():.3f}")
        print(f"[{fase}] MTTD={mttd(rows, fase):.2f}s MTTR={mttr(rows, fase):.2f}s")


if __name__ == "__main__":
    main()
