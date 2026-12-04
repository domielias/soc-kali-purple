#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update

# No existe un metapaquete "kali-linux-purple". El conjunto Kali Purple se
# entrega en estos metapaquetes de herramientas, alineados con las funciones
# del NIST CSF: Identify, Protect, Detect, Respond, Recover. Son los que dan a
# esta VM su rol de SOC / blue-team.
# sshpass: lo usa lab/attacks/CTRL-01.sh para autorizar una clave SSH
# temporal sin interacción. Instalarlo aquí (no dentro del script medido)
# evita que la propia instalación (un "dpkg half configured", nivel 7)
# contamine la ventana de medición de CTRL-01 (hallazgo del 2026-11-16).
apt-get install -y \
  kali-tools-identify \
  kali-tools-protect \
  kali-tools-detect \
  kali-tools-respond \
  kali-tools-recover \
  sshpass

echo "Metapaquetes Kali Purple (identify/protect/detect/respond/recover) instalados."
