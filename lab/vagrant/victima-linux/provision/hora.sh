#!/usr/bin/env bash
set -euo pipefail

# Hora común del laboratorio: UTC y NTP desde el SOC por la red de gestión.
# Ver soc-kali-purple/provision/07-hora.sh.

timedatectl set-timezone UTC

mkdir -p /etc/systemd/timesyncd.conf.d
cat >/etc/systemd/timesyncd.conf.d/laboratorio.conf <<'CONF'
[Time]
NTP=192.168.56.10
FallbackNTP=
CONF

systemctl unmask systemd-timesyncd
systemctl enable systemd-timesyncd
systemctl restart systemd-timesyncd
timedatectl set-ntp true
echo "Hora: UTC; NTP desde 192.168.56.10."
