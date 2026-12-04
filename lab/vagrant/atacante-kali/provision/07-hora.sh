#!/usr/bin/env bash
set -euo pipefail

# Hora común del laboratorio: UTC y NTP desde el SOC. El atacante solo está en
# la red de objetivos, así que usa la IP del SOC en ella (10.10.10.10).
# Ver soc-kali-purple/provision/07-hora.sh.

timedatectl set-timezone UTC

mkdir -p /etc/systemd/timesyncd.conf.d
cat >/etc/systemd/timesyncd.conf.d/laboratorio.conf <<'CONF'
[Time]
NTP=10.10.10.10
FallbackNTP=
CONF

systemctl unmask systemd-timesyncd
systemctl enable systemd-timesyncd
systemctl restart systemd-timesyncd
timedatectl set-ntp true
echo "Hora: UTC; NTP desde 10.10.10.10."
