#!/usr/bin/env bash
# Orquestador del laboratorio SOC
# (docs/superpowers/plans/2026-11-15-orquestador-pruebas-soc.md).
set -euo pipefail
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$RAIZ/lab/lib/comun.sh"

# run.sh controles [runs/<fecha>] [linea_base|final]: el run_dir siempre va
# en $2 (igual que el resto de subcomandos); la fase de controles es $3.
SUBCOMANDO="${1:?uso: run.sh <up|baseline|final|controles|informe|todo> [runs/<fecha>] [fase para controles]}"
RUN_DIR="${2:-$RAIZ/runs/$(date -u +%Y%m%dT%H%M%SZ)}"
mkdir -p "$RUN_DIR"
RUN_DIR="$(cd "$RUN_DIR" && pwd)"   # absoluto: cmd_carga cambia de directorio
CSV="$RUN_DIR/resultados.csv"

# --- Medición (Task 5): ventana con margen antes de t_attack (Entrada 63:
# el reloj puede desincronizarse, p. ej. tras un vagrant reload) ----------
medir() {
  local test_id="$1" fase="$2" t_attack="$3" sensor="${4:-wazuh}"
  local margen_desde
  margen_desde=$(date -u -d "$t_attack - 5 seconds" -Is)
  # Espera a que la alerta llegue a alerts.json: Zeek (T-12/T-13) tarda
  # unos segundos en cerrar el flujo, escribir el log y que logcollector lo
  # recoja (confirmado: 100114 tardó ~6s tras t_attack; el histórico ya
  # medía ~8s de MTTD para T-13). Consultar sin esperar da un FN falso.
  sleep 10
  ssh_vm soc-kali-purple \
    "sudo python3 /vagrant/herramientas/resumen-alertas.py $margen_desde --resumen-json /tmp/resumen-${test_id}-${fase}.json" \
    > /dev/null
  ssh_vm soc-kali-purple "sudo cat /tmp/resumen-${test_id}-${fase}.json" > "$RUN_DIR/${test_id}-${fase}-resumen.json"
  python3 -m eval.registrar "$test_id" "$fase" "$t_attack" \
    --resumen-json "$RUN_DIR/${test_id}-${fase}-resumen.json" --csv "$CSV" --sensor "$sensor"
}

medir_respuesta() {
  local test_id="$1" fase="$2" t_attack="$3" t_alert="$4"
  python3 -m eval.registrar "$test_id" "$fase" "$t_attack" \
    --resumen-json - --csv "$CSV" --t-alert "$t_alert"
}

extraer() {
  # extraer <campo> <fichero>: valor de la línea "campo=valor" (primera
  # coincidencia). La salida de winrm_vm lleva CRLF: se quita el \r final
  # para no romper datetime.fromisoformat en eval/registrar.py.
  sed -n "s/^${1}=//p" "$2" | tr -d '\r' | head -1
}

# --- Comprueba que no quede un bloqueo de una ejecución anterior (spec de
# diseño §5: "run.sh verifica el estado de las reglas de bloqueo antes de
# iniciar cualquier prueba y se niega a continuar si detecta un bloqueo
# activo"). Hallazgo de la revisión final (2026-11-16): esta comprobación
# no existía. Si T-03/T-14 se interrumpen entre el bloqueo y
# retirar-bloqueo.sh, la ejecución siguiente heredaría el corte y daría
# FN falsos en T-01/T-04/T-05/... contra victima-linux, sin que nadie lo
# note hasta revisar manualmente.
preflight_bloqueos() {
  local hay_bloqueo
  hay_bloqueo=$(ssh_vm victima-linux \
    'sudo nft list ruleset 2>/dev/null | grep -c "ip saddr 10.10.10.100"' 2>/dev/null || echo 0)
  hay_bloqueo=$(echo "$hay_bloqueo" | tr -d '\r' | tr -d '[:space:]')
  if [ "${hay_bloqueo:-0}" -gt 0 ] 2>/dev/null; then
    echo "ABORTADO: queda un bloqueo de Active Response activo en victima-linux" \
         "(regla nftables para 10.10.10.100). Ejecuta" \
         "'ssh_vm victima-linux \"sudo bash /vagrant-attacks/retirar-bloqueo.sh\"'" \
         "antes de continuar (ver docs/runbook-laboratorio.md §8)." >&2
    exit 1
  fi
}

# --- up: reconstruye las 4 VMs en orden (runbook §2: SOC primero) --------
cmd_up() {
  for maquina in soc-kali-purple victima-linux victima-windows atacante-kali; do
    (cd "$RAIZ/lab/vagrant/$maquina" && vagrant up)
  done
}

# --- Las 14 pruebas + 4 controles, en el modo de reglas que corresponda --
cmd_pruebas() {
  local fase="$1"
  preflight_bloqueos

  ssh_vm atacante-kali "sudo bash /vagrant-attacks/T-01.sh 10.10.10.22" > "$RUN_DIR/T-01-ejecucion.txt"
  medir "T-01" "$fase" "$(extraer t_attack "$RUN_DIR/T-01-ejecucion.txt")" suricata

  ssh_vm atacante-kali "bash /vagrant-attacks/T-02.sh 10.10.10.22" > "$RUN_DIR/T-02-ejecucion.txt"
  medir "T-02" "$fase" "$(extraer t_attack "$RUN_DIR/T-02-ejecucion.txt")" wazuh

  ssh_vm atacante-kali "bash /vagrant-attacks/T-04.sh 10.10.10.22" > "$RUN_DIR/T-04-ejecucion.txt"
  medir "T-04" "$fase" "$(extraer t_attack "$RUN_DIR/T-04-ejecucion.txt")" suricata

  ssh_vm atacante-kali "bash /vagrant-attacks/T-05.sh 10.10.10.22" > "$RUN_DIR/T-05-ejecucion.txt"
  medir "T-05" "$fase" "$(extraer t_attack "$RUN_DIR/T-05-ejecucion.txt")" auditd

  winrm_vm victima-windows 'C:\vagrant-attacks\T-06.ps1' > "$RUN_DIR/T-06-ejecucion.txt"
  medir "T-06" "$fase" "$(extraer t_attack "$RUN_DIR/T-06-ejecucion.txt")" sysmon

  ssh_vm victima-linux "sudo bash /vagrant-attacks/T-07.sh" > "$RUN_DIR/T-07-ejecucion.txt"
  medir "T-07" "$fase" "$(extraer t_attack "$RUN_DIR/T-07-ejecucion.txt")" wazuh
  ssh_vm victima-linux "sudo rm -f /etc/cron.d/tfm-persist"

  ssh_vm victima-linux "sudo bash /vagrant-attacks/T-08-linux.sh" > "$RUN_DIR/T-08-linux-ejecucion.txt"
  medir "T-08" "$fase" "$(extraer t_attack "$RUN_DIR/T-08-linux-ejecucion.txt")" auditd
  ssh_vm victima-linux "sudo bash /vagrant-attacks/T-08-linux.sh --revertir" > /dev/null

  winrm_vm victima-windows 'C:\vagrant-attacks\T-08-win.ps1' > "$RUN_DIR/T-08-win-ejecucion.txt" || true
  winrm_vm victima-windows 'C:\vagrant-attacks\T-08-win.ps1 -Revertir' > /dev/null || true

  if [ -f "$RAIZ/lab/attacks/T-09.ps1" ]; then
    winrm_vm victima-windows 'C:\vagrant-attacks\T-09.ps1' > "$RUN_DIR/T-09-ejecucion.txt" || true
    medir "T-09" "$fase" "$(extraer t_attack "$RUN_DIR/T-09-ejecucion.txt")" sysmon
  else
    echo "T-09 omitida: lab/attacks/T-09.ps1 no existe (ver docs/bitacora.md, Entrada 65)." >&2
  fi

  ssh_vm victima-linux "sudo bash /vagrant-attacks/T-10.sh" > "$RUN_DIR/T-10-ejecucion.txt"
  medir "T-10" "$fase" "$(extraer t_attack "$RUN_DIR/T-10-ejecucion.txt")" auditd

  ssh_vm atacante-kali "sudo bash /vagrant-attacks/T-11.sh 10.10.10.21" > "$RUN_DIR/T-11-ejecucion.txt" || true
  medir "T-11" "$fase" "$(extraer t_attack "$RUN_DIR/T-11-ejecucion.txt")" sysmon

  ssh_vm atacante-kali "sudo systemd-run --unit=exfil-tfm socat -u TCP-LISTEN:4444,reuseaddr OPEN:/dev/null" > /dev/null 2>&1 || true
  ssh_vm victima-linux "sudo bash /vagrant-attacks/T-13.sh 10.10.10.100" > "$RUN_DIR/T-13-ejecucion.txt"
  medir "T-13" "$fase" "$(extraer t_attack "$RUN_DIR/T-13-ejecucion.txt")" zeek
  ssh_vm atacante-kali "sudo systemctl stop exfil-tfm" > /dev/null 2>&1 || true

  if [ "$fase" = "final" ]; then
    # T-12 dispara 100113 (Zeek) pero firewall-drop no bloquea de verdad
    # (D-18: no lee data.id.orig_h) — nada que retirar después.
    ssh_vm atacante-kali "sudo bash /vagrant-attacks/T-12.sh 10.10.10.10" > "$RUN_DIR/T-12-ejecucion.txt"
    medir "T-12" "$fase" "$(extraer t_attack "$RUN_DIR/T-12-ejecucion.txt")" zeek

    ssh_vm atacante-kali "sudo bash /vagrant-attacks/T-03.sh 10.10.10.22" > "$RUN_DIR/T-03-ejecucion.txt"
    medir "T-03" "$fase" "$(extraer t_attack "$RUN_DIR/T-03-ejecucion.txt")" wazuh

    local t_attack_t03 t_alert_t14
    t_attack_t03=$(extraer t_attack "$RUN_DIR/T-03-ejecucion.txt")
    ssh_vm atacante-kali "bash /vagrant-attacks/T-14.sh 10.10.10.22" > "$RUN_DIR/T-14-ejecucion.txt"
    t_alert_t14=$(extraer t_alert "$RUN_DIR/T-14-ejecucion.txt")
    medir_respuesta "T-14" "$fase" "$t_attack_t03" "$t_alert_t14"
    ssh_vm victima-linux "sudo bash /vagrant-attacks/retirar-bloqueo.sh" > /dev/null
  else
    ssh_vm atacante-kali "sudo bash /vagrant-attacks/T-12.sh 10.10.10.10" > "$RUN_DIR/T-12-ejecucion.txt"
    medir "T-12" "$fase" "$(extraer t_attack "$RUN_DIR/T-12-ejecucion.txt")" zeek

    ssh_vm atacante-kali "sudo bash /vagrant-attacks/T-03.sh 10.10.10.22" > "$RUN_DIR/T-03-ejecucion.txt"
    medir "T-03" "$fase" "$(extraer t_attack "$RUN_DIR/T-03-ejecucion.txt")" wazuh
    # En línea base no hay Active Response (reglas propias no desplegadas):
    # T-14 "línea base" significa que no hubo contención.
    medir_respuesta "T-14" "$fase" "$(extraer t_attack "$RUN_DIR/T-03-ejecucion.txt")" ""
  fi
}

cmd_baseline() {
  (cd "$RAIZ/lab/vagrant/soc-kali-purple" && RULES_MODE=baseline vagrant provision --provision-with reglas)
  cmd_pruebas "linea_base"
}

cmd_final() {
  (cd "$RAIZ/lab/vagrant/soc-kali-purple" && vagrant provision --provision-with reglas)
  cmd_pruebas "final"
}

cmd_controles() {
  local fase="${1:-final}"

  # Hallazgo de la revisión final (2026-11-16): cmd_controles no desplegaba
  # ningún modo de reglas y dependía de qué se hubiera llamado antes
  # (cmd_baseline o cmd_final); en 'todo', las dos llamadas a
  # cmd_controles corren DESPUÉS de cmd_final, así que "linea_base" se
  # medía bajo las reglas finales. Ahora despliega el modo que toca,
  # igual que cmd_baseline/cmd_final.
  if [ "$fase" = "linea_base" ]; then
    (cd "$RAIZ/lab/vagrant/soc-kali-purple" && RULES_MODE=baseline vagrant provision --provision-with reglas)
  else
    (cd "$RAIZ/lab/vagrant/soc-kali-purple" && vagrant provision --provision-with reglas)
  fi

  ssh_vm soc-kali-purple "sudo bash /vagrant-attacks/CTRL-01.sh 10.10.10.22" > "$RUN_DIR/CTRL-01-ejecucion.txt"
  medir "CTRL-01" "$fase" "$(extraer t_attack "$RUN_DIR/CTRL-01-ejecucion.txt")" wazuh

  winrm_vm victima-windows 'C:\vagrant-attacks\CTRL-02.ps1' > "$RUN_DIR/CTRL-02-ejecucion.txt"
  medir "CTRL-02" "$fase" "$(extraer t_attack "$RUN_DIR/CTRL-02-ejecucion.txt")" sysmon

  winrm_vm victima-windows 'C:\vagrant-attacks\CTRL-03.ps1' > "$RUN_DIR/CTRL-03-ejecucion.txt"
  medir "CTRL-03" "$fase" "$(extraer t_attack "$RUN_DIR/CTRL-03-ejecucion.txt")" suricata

  ssh_vm victima-linux "sudo bash /vagrant-attacks/CTRL-04.sh" > "$RUN_DIR/CTRL-04-ejecucion.txt"
  medir "CTRL-04" "$fase" "$(extraer t_attack "$RUN_DIR/CTRL-04-ejecucion.txt")" zeek
}

cmd_informe() {
  python3 -m eval.confusion_matrix "$CSV" > "$RUN_DIR/matriz-confusion.txt" 2>&1 || true
  python3 - "$CSV" "$RAIZ/eval/resultados.csv" > "$RUN_DIR/informe-comparacion.md" << 'PY'
import csv, sys
nuevo, historico = sys.argv[1], sys.argv[2]
def leer(ruta):
    with open(ruta) as f:
        return {(r["test_id"], r["fase"]): r for r in csv.DictReader(f)}
a, b = leer(nuevo), leer(historico)
print("# Comparación con el histórico\n")
print("| Prueba | Fase | detected (nuevo) | detected (histórico) | Igual |")
print("|---|---|---|---|---|")
for clave in sorted(set(a) | set(b)):
    fa, fb = a.get(clave, {}), b.get(clave, {})
    da, db = fa.get("detected", "?"), fb.get("detected", "?")
    print(f"| {clave[0]} | {clave[1]} | {da} | {db} | {'sí' if da == db else '**NO**'} |")
PY
  echo "Informe en: $RUN_DIR/informe-comparacion.md y $RUN_DIR/matriz-confusion.txt"
}

cmd_carga() {
  preflight_bloqueos
  # rafaga.sh usa cd relativos (soc-kali-purple, atacante-kali, ...): debe
  # invocarse desde lab/vagrant/.
  (cd "$RAIZ/lab/vagrant" && bash "$RAIZ/lab/attacks/files/rafaga.sh" "$RUN_DIR")
  for test_id in T-01 T-02 T-06 T-10 T-13; do
    # tr 'A-Z-' 'a-z' NO funciona como cabría esperar: los conjuntos tienen
    # longitudes distintas y '-' termina mapeando a 'z' ("T-01" -> "tz01").
    # Se borra el guion aparte.
    local archivo="$RUN_DIR/$(echo "$test_id" | tr -d '-' | tr 'A-Z' 'a-z').txt"
    [ -f "$archivo" ] || continue
    local t_attack
    t_attack=$(sed -n "s/^.*t_attack //p" "$archivo" | tr -d '\r' | head -1)
    [ -z "$t_attack" ] && continue
    medir "$test_id" "carga" "$t_attack"
  done
}

case "$SUBCOMANDO" in
  up) cmd_up ;;
  baseline) cmd_baseline ;;
  final) cmd_final ;;
  controles) cmd_controles "${3:-final}" ;;
  carga) cmd_carga ;;
  informe) cmd_informe ;;
  todo) cmd_up; cmd_baseline; cmd_final; cmd_controles linea_base; cmd_controles final; cmd_carga; cmd_informe ;;
  *) echo "subcomando desconocido: $SUBCOMANDO" >&2; exit 1 ;;
esac

echo "Ejecución en: $RUN_DIR"
