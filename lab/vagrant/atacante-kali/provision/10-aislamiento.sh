#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# El NIC NAT de Vagrant (eth0) da salida a Internet y, a través del host, a la
# red de gestión. Esta regla impide que el atacante inicie conexiones por eth0;
# solo responde a la sesión de control (vagrant ssh) y renueva DHCP.
#
# Reversible para instalar paquetes:
#   vagrant ssh -c "sudo nft delete table inet aislamiento"
# y se restaura con: vagrant provision --provision-with aislamiento

command -v nft >/dev/null || { apt-get update; apt-get install -y nftables; }

cat >/etc/nftables.conf <<'NFT'
#!/usr/sbin/nft -f
table inet aislamiento
delete table inet aislamiento
table inet aislamiento {
  chain output {
    type filter hook output priority 0; policy accept;
    oifname "eth0" ct state established,related accept
    oifname "eth0" udp dport 67 accept
    oifname "eth0" counter drop
  }
}
NFT

systemctl enable nftables
nft -f /etc/nftables.conf
echo "Aislamiento aplicado: sin conexiones nuevas por eth0."
