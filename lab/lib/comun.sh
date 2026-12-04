#!/usr/bin/env bash
# Helpers de orquestación compartidos por run.sh y los scripts de medición.
# Un solo `vagrant ssh`/`vagrant winrm` a la vez por VM (runbook §7): se
# serializan con flock en vez de prohibirlos a mano.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCKDIR="${TMPDIR:-/tmp}/lab-soc-locks"
mkdir -p "$LOCKDIR"

utc_ahora() { date -u -Is; }

ssh_vm() {
  local maquina="$1" cmd="$2"
  local lock="$LOCKDIR/$maquina.lock"
  (
    flock -w 120 9 || { echo "ssh_vm: no se pudo bloquear $maquina en 120s" >&2; exit 1; }
    cd "$RAIZ/lab/vagrant/$maquina"
    vagrant ssh -c "$cmd"
  ) 9>"$lock"
}

winrm_vm() {
  local maquina="$1" cmd="$2"
  local lock="$LOCKDIR/$maquina.lock"
  (
    flock -w 120 9 || { echo "winrm_vm: no se pudo bloquear $maquina en 120s" >&2; exit 1; }
    cd "$RAIZ/lab/vagrant/$maquina"
    vagrant winrm -s powershell -c "$cmd"
  ) 9>"$lock"
}
