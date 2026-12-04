#!/usr/bin/env bash
set -euo pipefail

# Fija las IP estáticas del SOC con NetworkManager, que por defecto usa DHCP:
# - eth2 (objetivos): sin DHCP en el segmento, la NIC se queda sin IP.
# - eth1 (gestión): la red host-only tiene DHCP de VirtualBox, que añadiría una
#   segunda IP dinámica, fuera del plano de red.

fijar() {
  local iface="$1" ip="$2" con="$3"

  # Eliminar la conexión automática. Lectura por líneas: los nombres de NM llevan
  # espacios, p. ej. "Wired connection 3".
  nmcli -t -f NAME,DEVICE connection show | awk -F: -v d="$iface" '$2==d{print $1}' |
  while IFS= read -r c; do
    [ "$c" = "$con" ] || nmcli connection delete "$c" || true
  done

  if nmcli -t -f NAME connection show | grep -qx "$con"; then
    nmcli connection modify "$con" ipv4.addresses "$ip" ipv4.method manual \
      ipv4.never-default yes ipv6.method ignore connection.interface-name "$iface"
  else
    nmcli connection add type ethernet con-name "$con" ifname "$iface" \
      ipv4.addresses "$ip" ipv4.method manual ipv4.never-default yes ipv6.method ignore
  fi

  nmcli connection up "$con"
  ip -brief addr show "$iface"
  echo "Red fijada: ${iface} -> ${ip}"
}

fijar eth1 "192.168.56.10/24" "gestion"
fijar eth2 "10.10.10.10/24" "objetivos"
