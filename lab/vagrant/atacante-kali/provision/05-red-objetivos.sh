#!/usr/bin/env bash
set -euo pipefail

# La red de objetivos (intnet lab-objetivos) es la NIC2 = eth1 en esta VM.
# Igual que en el SOC, NetworkManager la deja pidiendo un DHCP inexistente.

IFACE="eth1"
IP="10.10.10.100/24"
CON="objetivos"

# Eliminar cualquier conexión DHCP automática que NM haya creado para la NIC.
nmcli -t -f NAME,DEVICE connection show | awk -F: -v d="$IFACE" '$2==d{print $1}' |
while IFS= read -r c; do
  [ "$c" = "$CON" ] || nmcli connection delete "$c" || true
done

if nmcli -t -f NAME connection show | grep -qx "$CON"; then
  nmcli connection modify "$CON" ipv4.addresses "$IP" ipv4.method manual \
    ipv4.never-default yes ipv6.method ignore connection.interface-name "$IFACE"
else
  nmcli connection add type ethernet con-name "$CON" ifname "$IFACE" \
    ipv4.addresses "$IP" ipv4.method manual ipv4.never-default yes ipv6.method ignore
fi

nmcli connection up "$CON"
ip -brief addr show "$IFACE"
echo "Red de objetivos fijada: ${IFACE} -> ${IP}"
