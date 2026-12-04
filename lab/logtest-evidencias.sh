#!/usr/bin/env bash
# Genera evidencias/T-NN/logtest.txt pasando por wazuh-logtest (en el SOC) el
# `full_log` real de la primera alerta de cada prueba (primera-alerta.json).
# Uso: lab/logtest-evidencias.sh T-03 T-05 ...   (por defecto, las que tienen
# un full_log que logtest pueda decodificar: T-03 T-05 T-10 T-12 T-13)
# No sirve para Windows (el socket de logtest no aplica el decoder EventChannel,
# runbook §8) ni para syscheck/FIM (T-07: el evento no es una línea de log).
set -euo pipefail
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRUEBAS=("$@"); [ ${#PRUEBAS[@]} -gt 0 ] || PRUEBAS=(T-03 T-05 T-10 T-12 T-13)
for t in "${PRUEBAS[@]}"; do
  json="$RAIZ/evidencias/$t/primera-alerta.json"
  b64="$(python3 -I -c 'import base64,json,sys; print(base64.b64encode(json.load(open(sys.argv[1]))["full_log"].encode()).decode())' "$json")"
  # un solo vagrant ssh a la vez contra el SOC; timeout porque logtest espera indefinidamente
  ( cd "$RAIZ/lab/vagrant/soc-kali-purple" &&
    vagrant ssh -c "echo $b64 | base64 -d | sudo timeout 20 /var/ossec/bin/wazuh-logtest 2>&1" ) \
    | tr -d '\r' > "$RAIZ/evidencias/$t/logtest.txt"
  echo "$t -> evidencias/$t/logtest.txt"
done
