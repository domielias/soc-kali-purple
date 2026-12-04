#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update && apt-get install -y docker.io
systemctl enable --now docker

docker rm -f dvwa 2>/dev/null || true
# Logs de Apache en el host: dentro del contenedor el agente Wazuh no los ve.
mkdir -p /var/log/dvwa
docker run -d --name dvwa --restart unless-stopped -p 80:80 \
  -v /var/log/dvwa:/var/log/apache2 vulnerables/web-dvwa

# Inicializar la base de datos: sin esto, DVWA solo redirige a setup.php.
JAR=$(mktemp)
trap 'rm -f "$JAR"' EXIT
token() { sed -n "s/.*user_token' value='\([0-9a-f]*\)'.*/\1/p"; }

for _ in $(seq 1 30); do
  curl -sf -o /dev/null http://localhost/login.php && break
  sleep 2
done

T=$(curl -s -c "$JAR" -b "$JAR" http://localhost/setup.php | token)
curl -s -c "$JAR" -b "$JAR" -o /dev/null \
  --data-urlencode "create_db=Create / Reset Database" \
  --data-urlencode "user_token=$T" http://localhost/setup.php

# Verificación real: login con admin/password y acceso a una página interna.
T=$(curl -s -c "$JAR" -b "$JAR" http://localhost/login.php | token)
curl -s -c "$JAR" -b "$JAR" -o /dev/null \
  -d "username=admin&password=password&Login=Login&user_token=$T" http://localhost/login.php
CODE=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' http://localhost/index.php)
[ "$CODE" = "200" ] || { echo "DVWA no inicializada (index.php=$CODE)"; exit 1; }
echo "DVWA inicializada: login admin correcto."
