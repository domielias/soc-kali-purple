#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

VERSION="4.14.9-1"   # El agente no puede ser más nuevo que el manager.
MANAGER="192.168.56.10"
OSSEC="/var/ossec/etc/ossec.conf"
STATE="/var/ossec/var/run/wazuh-agentd.state"

conectado() {
  for _ in $(seq 1 12); do
    sleep 5
    grep -q "^status='connected'" "$STATE" 2>/dev/null && return 0
  done
  return 1
}

# El agente va antes que auditd: así su ossec.conf no incluye ya audit.log y el
# fragmento no duplica la lectura.
if ! dpkg -s wazuh-agent >/dev/null 2>&1; then
  curl -fsSL https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor --yes -o /usr/share/keyrings/wazuh.gpg
  echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
  apt-get update
  WAZUH_MANAGER="$MANAGER" WAZUH_AGENT_NAME="victima-linux" apt-get install -y "wazuh-agent=${VERSION}"
  apt-mark hold wazuh-agent
fi

apt-get install -y auditd
cp /vagrant/provision/auditd.rules /etc/audit/rules.d/laboratorio.rules
augenrules --load >/dev/null
REGLAS=$(auditctl -l)
grep -q 'shadow_read' <<< "$REGLAS" || { echo "Reglas de auditd sin cargar"; exit 1; }

# journald recibe también los registros del kernel y el agente, que lo lee, los
# enviaría duplicados y sin decodificar. La fuente de auditoría es audit.log.
systemctl mask --now systemd-journald-audit.socket
systemctl restart systemd-journald

# auditd, logs de DVWA y FIM (idempotente).
if ! grep -q '/var/log/dvwa/access.log' "$OSSEC"; then
  cat /vagrant/provision/agent.snippets.conf >> "$OSSEC"
fi

systemctl enable wazuh-agent
systemctl restart wazuh-agent

# Tras reconstruir el SOC la clave guardada deja de valer: se pide una nueva.
if ! conectado; then
  systemctl stop wazuh-agent
  : > /var/ossec/etc/client.keys
  systemctl start wazuh-agent
  conectado || { echo "El agente no conecta con ${MANAGER}"; exit 1; }
fi
echo "Agente Wazuh conectado a ${MANAGER}; auditd y FIM activos."
