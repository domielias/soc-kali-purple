# Esquema de eval/resultados.csv

Una fila por ejecución (ataque o control benigno).

- `test_id`: T-01..T-14 o CTRL-01..CTRL-04
- `fase`: `linea_base` (antes de la regla propia, Step 1) | `final` (con ella, Step 4).
  Las métricas usan `final` por defecto; `linea_base` mide Wazuh sin reglas propias.
  `carga` (Task 28): la misma prueba repetida en una ráfaga de pruebas en paralelo; no
  cuenta en las métricas `final` y mide la detección y el MTTD bajo carga.
- `kind`: `attack` | `benign`
- `expected`: `alert` | `no_alert`  (verdad-base)
- `detected`: `1` si Wazuh generó la alerta esperada, `0` si no
- `t_attack`: ISO8601 de la ejecución, **con zona horaria** (`date -u -Is` en la VM
  que lanza el vector, p. ej. `2026-11-09T03:25:07+00:00`)
- `t_alert`: ISO8601 de la alerta, con zona: el campo `timestamp` de Wazuh
  (`2026-11-09T03:25:09.123+0000`). Vacío si no hubo alerta.
  En T-14 (respuesta) es el instante de la contención: `mttd` la excluye y `mttr` la usa
  (`RESPUESTA` en `eval/confusion_matrix.py`).

Todas las VMs usan UTC y toman la hora del SOC por NTP (runbook §4). `mttd`
rechaza una marca sin zona, porque el host y las VMs han usado zonas distintas.
- `sensor`: `suricata` | `zeek` | `sysmon` | `auditd` | `wazuh`
- `rule_id`: id de la regla Wazuh que disparó
- `mitre_id`: Txxxx (vacío para benignos)
- `notes`: observaciones

## Interpretación (matriz de confusión)

| kind   | expected  | detected | clasificación |
|--------|-----------|----------|---------------|
| attack | alert     | 1        | VP (verdadero positivo) |
| attack | alert     | 0        | FN (falso negativo) |
| benign | no_alert  | 1        | FP (falso positivo) |
| benign | no_alert  | 0        | VN (verdadero negativo) |

Consumido por `eval/confusion_matrix.py` (Task 25) y `eval/matriz_deteccion.py` (Task 27) y alimentado por cada tarea de
detección (Tasks 11–24) y de controles benignos (Task 26).
