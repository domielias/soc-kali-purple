#!/usr/bin/env bash
set -euo pipefail

# D-11: desde la red de objetivos, el atacante no debe poder alterar el SIEM ni las
# mediciones. En eth2 solo se aceptan conexiones nuevas de NTP (el atacante toma la
# hora del SOC) y ping. Quedan fuera Wazuh (443, 1514, 1515, 55000), SSH (22) y Zeek.
# La captura de Suricata y Zeek no pasa por netfilter: siguen viendo todo el tráfico.
# La red de gestión (eth1: agentes, dashboard) y el NAT de Vagrant no cambian.
#
# Reversible: vagrant ssh -c "sudo nft delete table inet d11"
# y se restaura con: vagrant provision --provision-with cortafuegos

IFACE="eth2"

cat >/etc/nftables.conf <<NFT
#!/usr/sbin/nft -f
# Solo la tabla del laboratorio, sin vaciar el resto de reglas.
table inet d11
delete table inet d11
table inet d11 {
  chain input {
    type filter hook input priority 0; policy accept;
    iifname "${IFACE}" ct state established,related accept
    iifname "${IFACE}" udp dport 123 accept
    iifname "${IFACE}" icmp type echo-request accept
    iifname "${IFACE}" counter drop
  }
}
NFT

systemctl enable nftables
nft -f /etc/nftables.conf
echo "Cortafuegos D-11 aplicado en ${IFACE}: solo NTP y ping desde objetivos."
