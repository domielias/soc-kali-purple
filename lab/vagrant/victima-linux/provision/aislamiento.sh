#!/usr/bin/env bash
set -euo pipefail

# El NIC NAT de Vagrant (eth0) da salida a Internet y, a través del host, a la
# red de gestión. Se cortan las conexiones nuevas que salen por él, tanto del
# propio sistema (output) como de los contenedores de Docker (forward). Solo se
# permiten las respuestas a la sesión de control (vagrant ssh) y DHCP.
#
# Reversible para instalar paquetes (por ejemplo, al reaprovisionar "agente"):
#   vagrant ssh -c "sudo nft delete table inet aislamiento"
# y se restaura con: vagrant provision --provision-with aislamiento

NAT_IF=$(ip -o -4 addr show | awk '$4 ~ /^10\.0\.2\./ {print $2; exit}')
[ -n "$NAT_IF" ] || { echo "No se encuentra el NIC NAT (10.0.2.x)." >&2; exit 1; }

cat >/etc/nftables.conf <<NFT
#!/usr/sbin/nft -f
# Solo la tabla del laboratorio: Docker gestiona las suyas.
table inet aislamiento
delete table inet aislamiento
table inet aislamiento {
  chain output {
    type filter hook output priority 0; policy accept;
    oifname "${NAT_IF}" ct state established,related accept
    oifname "${NAT_IF}" udp dport 67 accept
    oifname "${NAT_IF}" counter drop
  }
  chain forward {
    type filter hook forward priority 0; policy accept;
    oifname "${NAT_IF}" counter drop
  }
}
NFT

systemctl enable nftables
nft -f /etc/nftables.conf
echo "Aislamiento aplicado: sin conexiones nuevas por ${NAT_IF}."
