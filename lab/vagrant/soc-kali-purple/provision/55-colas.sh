#!/usr/bin/env bash
set -euo pipefail

# Task 28: cola de salida del logcollector del manager. Con el valor por defecto (1024) se
# desbordó en la ráfaga de pruebas en paralelo («Target 'agent' message queue is full») y
# se perdió la línea de conn.log de la exfiltración (T-13): un FN por saturación. Se
# sube a 16384 en local_internal_options.conf (no lo pisan las actualizaciones). Idempotente.
#   vagrant provision --provision-with colas

LOCAL="/var/ossec/etc/local_internal_options.conf"
VALOR=16384

if grep -q "^logcollector.queue_size=" "$LOCAL"; then
  sed -i "s/^logcollector.queue_size=.*/logcollector.queue_size=${VALOR}/" "$LOCAL"
else
  printf '\n# Task 28: cola del logcollector (por defecto 1024)\nlogcollector.queue_size=%s\n' "$VALOR" >> "$LOCAL"
fi

systemctl restart wazuh-manager
systemctl is-active wazuh-manager
echo "Cola del logcollector: $(grep '^logcollector.queue_size=' "$LOCAL")."
