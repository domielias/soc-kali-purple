#!/usr/bin/env bash
# Guarda de red para los vectores de ataque (spec D-21). Todo script de
# lab/attacks/ que lance tráfico contra una IP debe llamar a esta función
# con el destino antes de ejecutar nada.
RED_LABORATORIO='^10\.10\.10\.[0-9]+$'

guardar_destino() {
  local destino="$1"
  if [[ ! "$destino" =~ $RED_LABORATORIO ]]; then
    echo "ABORTADO: '$destino' no está en la red de objetivos (10.10.10.0/24)." >&2
    exit 1
  fi
}
