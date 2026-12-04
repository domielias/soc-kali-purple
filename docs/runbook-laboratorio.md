# Runbook del laboratorio SOC

Comandos reales para operar, verificar y recuperar el laboratorio. El plan indica
**qué** construir; este documento indica **cómo operarlo** y se actualiza cuando
cambia un procedimiento. Los comandos funcionan desde cualquier carpeta del
repositorio; un bloque sin `cd` continúa en la carpeta del bloque anterior.

## 1. Requisitos del host

```bash
vagrant --version            # usado: 2.4.9
VBoxManage --version         # usado: 7.2.22
vagrant plugin install vagrant-reload
df -h ~                      # Windows necesita unos 45 GB libres al instalarse
```

## 2. Acceso y credenciales

Los valores por defecto de las máquinas se indican aquí. Las claves generadas por
Wazuh están en `lab/vagrant/wazuh-passwords.local.txt`, ignorado por git, y el resumen
de accesos en `lab/vagrant/CREDENCIALES.local.md`. No deben
incluirse en commits, capturas de la memoria ni en `evidencias/`.

| Máquina         | Entrar                                   | Usuario / clave       | Administrador                        |
| --------------- | ---------------------------------------- | --------------------- | ------------------------------------ |
| soc-kali-purple | `vagrant ssh`                            | `vagrant` / `vagrant` | `sudo` sin clave; `root` / `vagrant` |
| atacante-kali   | `vagrant ssh`                            | `vagrant` / `vagrant` | `sudo` sin clave; `root` / `vagrant` |
| victima-linux   | `vagrant ssh`                            | `vagrant` / `vagrant` | `sudo` sin clave; `root` bloqueado   |
| victima-windows | `vagrant winrm -s powershell -c "<cmd>"` | `vagrant` / `vagrant` | administrador local                  |
| DVWA            | `http://10.10.10.22`                     | `admin` / `password`  | nivel de seguridad `low`             |

Comprobado: las claves Linux contra `/etc/shadow`, Windows por WinRM y DVWA con un
login real. El acceso por RDP y por consola gráfica no se ha probado.

Dashboard de Wazuh: `https://192.168.56.10`, usuario `admin`. El certificado es
autofirmado. Para recuperar todas las claves de Wazuh:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c "sudo tar -O -xf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt"
```

## 3. Arranque

Orden: `soc-kali-purple` → `victima-linux` → `victima-windows` → `atacante-kali`.

```bash
cd lab/vagrant/<maquina>
vagrant validate
vagrant up
vagrant status
vagrant snapshot list
```

Para trabajos largos, conservar el código de salida real. Sin `pipefail`, `tee`
oculta el fallo:

```bash
set -o pipefail
vagrant up 2>&1 | tee up.log
```

Los provisioners se ejecutan en el primer `vagrant up` de cada VM. Para volver a
aplicar uno concreto:

```bash
vagrant provision --provision-with <base|red|hora|wazuh|suricata|zeek|reglas|active-response|paneles|colas|cortafuegos|dvwa|agente|sysmon|scriptblock|smb|aislamiento>
```

Provisioners por máquina:

| Máquina         | Provisioners           |
| --------------- | ---------------------- |
| soc-kali-purple | `base`, `red`, `hora`, `wazuh`, `suricata`, `zeek`, `reglas`, `active-response`, `paneles`, `colas`, `cortafuegos` |
| victima-linux   | `hora`, `dvwa`, `agente`, `aislamiento` |
| atacante-kali   | `red`, `hora`, `aislamiento` |
| victima-windows | `hora`, `sysmon`, `scriptblock`, `agente`, `smb`, `cortafuegos`, `aislamiento` |

`aislamiento` es siempre el último: corta la salida a Internet. Los provisioners que
instalan paquetes (`agente` en Linux, `dvwa`, `sysmon`) necesitan abrirla antes (ver
«Aislamiento» en la sección 4). El SOC debe crearse primero: es el servidor NTP.

## 3.1 Reconstrucción desde cero

Borra las cuatro VMs y sus snapshots, y Wazuh genera claves nuevas. No se puede
deshacer: antes hay que guardar cualquier dato de `evidencias/` que siga en las VMs.

Requisitos: unos 100 GB libres en `/home` después de borrar, conexión estable y el
equipo enchufado. Medido el 2026-11-08 con la Fase 2 completa y las boxes ya
descargadas: la creación consumió 85 GB y los snapshots otros 6 GB. Tardó 32
minutos: 22 el SOC, 2 Linux, 5 Windows y 1 el atacante.

**Alcance de la prueba (2026-11-08):** incluye todos los provisioners hasta la Task 10:
Suricata, Zeek, red fija de `eth1`, Sysmon y los dos agentes Wazuh. No cubre
reconstruir solo el SOC con los agentes ya registrados (ver sección 4), ni los
provisioners añadidos después: `hora`, `smb`, `cortafuegos`, el `aislamiento` de las
víctimas y la supresión de la firma 2221036. Se aplicaron sobre las VMs ya creadas, se verificaron
con la sección 4 y se ejecutaron dos veces sin duplicar nada (2026-11-09). `hora.ps1`
termina bien aunque el SOC no responda: w32time reintenta solo. Los provisioners de la
Fases 3 y 4 (`reglas`, `active-response`, `paneles` y `colas`) tampoco se han probado en una
reconstrucción: solo se han aplicado sobre el SOC ya creado.

**Reconstrucción completa verificada el 2026-12-01** (nada de la lista anterior queda fuera: `vagrant up` aplicó todos los provisioners, incluidos `hora`, `smb`, `cortafuegos`, `aislamiento`, `reglas`, `active-response`, `paneles` y `colas`). Salieron todos los mensajes de «Esperado» del paso 2 y la sección 4 se cumplió con tres diferencias, anotadas en esa sección: la alerta de Suricata es `100101` y no `86601`, el desfase de Windows fue de +654,7 ms y el panel y las 14 reglas estaban desplegados. Con el orquestador (`./lab/run.sh todo`, carpeta `runs/20261201T034745Z`) la detección final fue de 13 de 14: **T-09 no se detectó** porque la regla `100115` busca el campo `win.eventdata.threat Name` y esta instalación (Wazuh 4.14.11, agente 4.14.9, Zeek 9.0.1, Suricata 8.0.8) lo entrega como `win.eventdata.threatName`; Defender sí detectó el vector (evento 1116/1117, `HackTool:Win32/DumpLsass.H`). Los nombres de campo que genera Wazuh pueden cambiar entre versiones de la rama 4.14, que no está fijada.

1. Borrar las máquinas:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant"
for m in atacante-kali victima-windows victima-linux soc-kali-purple; do (cd $m && vagrant destroy -f); done
```

2. Crearlas en orden. El SOC instala los paquetes Kali y Wazuh, y es lo más largo:

```bash
set -o pipefail
for m in soc-kali-purple victima-linux victima-windows atacante-kali; do (cd $m && vagrant up 2>&1 | tee up-$m.tmp) || break; done
```

Esperado: `Metapaquetes Kali Purple`, `Red fijada` (dos veces), `Installation finished`,
`Suricata activo`, `Zeek activo`, `DVWA inicializada`, `Agente Wazuh conectado` (dos
veces), `Script Block Logging activo`, `Hora: UTC` (cuatro veces), `SMB abierto`,
`Reglas propias desplegadas`, `Active Response firewall-drop activo`, `Paneles del TFM importados`, `Cola del logcollector: logcollector.queue_size=16384`, `Cortafuegos D-11 aplicado` (dos veces) y `Aislamiento aplicado` (tres veces). La línea `Sysmon activo`
no aparece aunque Sysmon se instale bien; en su lugar sale `Sysmon64 started`.

3. Guardar las claves nuevas y borrar los registros, que también las contienen:

```bash
(cd soc-kali-purple && vagrant ssh -c "sudo tar -O -xf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt") > wazuh-passwords.local.txt
chmod 600 wazuh-passwords.local.txt
rm -f */up-*.tmp
```

Cualquier otra copia de la clave anterior queda desactualizada.

4. Repetir toda la sección 4.

5. Guardar los snapshots:

```bash
for m in soc-kali-purple victima-linux victima-windows atacante-kali; do (cd $m && vagrant snapshot save base-limpia); done
```

## 4. Verificación

### SOC y Wazuh

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'ip -brief addr | grep -E "eth1|eth2"'
vagrant ssh -c 'dpkg -l | awk "/kali-tools-(identify|protect|detect|respond|recover)/{print \$2, \$3}"'
vagrant ssh -c 'for s in wazuh-manager wazuh-indexer wazuh-dashboard; do echo "$s: $(systemctl is-active $s)"; done'
vagrant ssh -c 'curl -sk -o /dev/null -w "%{http_code}\n" https://192.168.56.10'
```

Esperado: solo `192.168.56.10` en `eth1` y `10.10.10.10` en `eth2`, cinco
metapaquetes, tres servicios `active` y HTTP `302`.

Salud del indexer, sin mostrar la clave:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'P=$(sudo tar -O -xf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt | grep -A1 "indexer_username: .admin." | sed -n "s/.*indexer_password: .\(.*\)./\1/p"); curl -sk -u "admin:$P" "https://127.0.0.1:9200/_cluster/health?pretty" | grep -E "\"status\"|active_shards_percent"'
```

Esperado: `green` y `100.0`.

### Suricata e ingesta en Wazuh

Prueba de punta a punta. Sin `-n`, `nmap` se bloquea en el atacante porque el DNS
por el NAT está cerrado:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/atacante-kali"
vagrant ssh -c 'sudo timeout 60 nmap -n -Pn -sV --script=http-title -p 22,80 10.10.10.22 | tail -1'
sleep 12
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'systemctl is-active suricata; sudo grep -c "Nmap Scripting Engine" /var/log/suricata/eve.json; sudo grep "Nmap Scripting Engine" /var/ossec/logs/alerts/alerts.json | tail -1 | python3 -c "import sys,json; a=json.loads(sys.stdin.read()); print(a[\"rule\"][\"id\"], a[\"decoder\"][\"name\"], a[\"data\"][\"src_ip\"], a[\"data\"][\"alert\"][\"signature\"])"'
```

Esperado: `active`, un recuento mayor que 0 y una alerta `json 10.10.10.100` cuyo identificador depende de las reglas desplegadas: `100101` con el catálogo completo (lo normal tras un `vagrant up`, que ya despliega `reglas`) y `86601` en modo línea base (`RULES_MODE=baseline`). Comprobado con `100101` en la reconstrucción del 2026-12-01.

La firma 2221036 (`SURICATA HTTP Response excessive header repetition`) está suprimida
para las respuestas de `10.10.10.22`: DVWA repite `Set-Cookie: PHPSESSID` en todas sus
páginas y la firma saltaba con tráfico normal. Sigue activa para el resto de la red.

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'sudo grep -x "suppress gen_id 1, sig_id 2221036, track by_src, ip 10.10.10.22" /etc/suricata/threshold.config; grep "^threshold-file" /etc/suricata/suricata.yaml'
```
`wazuh-logtest` espera entrada indefinidamente: usarlo siempre con `timeout`.

### Zeek e ingesta en Wazuh

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/atacante-kali"
vagrant ssh -c 'dig +time=1 +tries=1 runbook.lab.local @10.10.10.22 >/dev/null; true'
sleep 12
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'systemctl is-active zeek; sudo /opt/zeek/bin/zeekctl status | tail -1; sudo tail -1 /opt/zeek/logs/current/dns.log | cut -c1-120; sudo lsof -c wazuh-logcoll | grep -c /opt/zeek/spool/zeek'
```

Esperado: `active`, `running`, una línea JSON y `5` ficheros abiertos por Wazuh.

Wazuh no tiene reglas para Zeek: un evento bien ingerido no genera alerta hasta que
exista una regla propia. Los eventos llevan las etiquetas `sensor: zeek` y `zeek_log`.

### Víctima Linux y DVWA

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/victima-linux"
vagrant ssh -c 'ip -brief addr | grep -E "eth1|eth2"; sudo docker ps --format "{{.Names}} {{.Status}}"'
```

Un `302` en la raíz **no** demuestra que DVWA funcione: también ocurre sin base de
datos. La prueba válida es un login real desde el atacante:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/atacante-kali"
vagrant ssh -c 'J=$(mktemp); T=$(curl -s -c $J -b $J http://10.10.10.22/login.php | sed -n "s/.*user_token. value=.\([0-9a-f]*\).*/\1/p"); curl -s -c $J -b $J -o /dev/null -d "username=admin&password=password&Login=Login&user_token=$T" http://10.10.10.22/login.php; curl -s -b $J -o /dev/null -w "%{http_code}\n" http://10.10.10.22/index.php; rm -f $J'
```

Esperado: `200`.

### Aislamiento del atacante

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/atacante-kali"
vagrant ssh -c 'for t in 10.10.10.10 10.10.10.22 192.168.56.1 192.168.56.10 1.1.1.1; do ping -c1 -W2 $t >/dev/null 2>&1 && echo "$t ALCANZABLE" || echo "$t no alcanzable"; done'
```

Esperado: alcanza solo las direcciones `10.10.10.x`.

Para instalar paquetes hay que abrir temporalmente la salida y volver a cerrarla:

```bash
vagrant ssh -c "sudo nft delete table inet aislamiento"
vagrant provision --provision-with aislamiento
```

### Aislamiento de las víctimas

Las víctimas cortan las conexiones nuevas por el NAT de Vagrant; la red de gestión
(agentes Wazuh, NTP) y la de objetivos siguen abiertas. En Linux también se corta la
salida de los contenedores de Docker.

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/victima-linux"
vagrant ssh -c 'curl -s -m5 -o /dev/null https://packages.wazuh.com && echo "host ABIERTO" || echo "host bloqueado"; sudo docker exec dvwa php -r "echo @fsockopen(\"1.1.1.1\",80,\$e,\$m,5) ? \"contenedor ABIERTO\n\" : \"contenedor bloqueado\n\";"'
cd ../victima-windows
vagrant winrm -s powershell -c '(Test-NetConnection 1.1.1.1 -Port 443 -WarningAction SilentlyContinue).TcpTestSucceeded'
```

Esperado: `host bloqueado`, `contenedor bloqueado` y `False`.

Para abrirla temporalmente:

```bash
# victima-linux
vagrant ssh -c "sudo nft delete table inet aislamiento"
# victima-windows
vagrant winrm -s powershell -c 'Remove-NetFirewallRule -Name Laboratorio-NAT-TCP,Laboratorio-NAT-UDP,Laboratorio-NAT-ICMP'
# en ambas, para cerrarla de nuevo
vagrant provision --provision-with aislamiento
```

### Hora común

Todas las VMs usan UTC. El SOC se sincroniza por Internet con chrony y sirve NTP: las
víctimas lo usan por la red de gestión (`192.168.56.10`) y el atacante por la de
objetivos (`10.10.10.10`). VirtualBox no copia la hora del host
(`GetHostTimeDisabled`): se desactivó
por precaución (un Windows llegó a medirse 3,6 s desfasado del SOC; la causa no está demostrada, véase `evidencias/hora/`). El ajuste se aplica al arrancar la VM: tras cambiarlo, `vagrant reload`.

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'date; chronyc -n tracking | grep -E "Reference|Stratum"'
cd ../victima-linux
vagrant ssh -c 'timedatectl timesync-status | grep -E "Server|Offset"'
cd ../atacante-kali
vagrant ssh -c 'timedatectl timesync-status | grep -E "Server|Offset"'
cd ../victima-windows
vagrant winrm -s powershell -c 'w32tm /stripchart /computer:192.168.56.10 /samples:3 /dataonly'
```

Esperado: el SOC en `UTC` con un servidor de Internet como referencia (estrato 2 a 4)
y desfases por debajo de 50 ms. Medido el 2026-11-09: Linux 0,4 ms, atacante 0,3 ms
y Windows 7,5 ms. **Reconstrucción del 2026-12-01:** Linux −1,3 ms y atacante +16,9 ms, pero Windows marcó **+654,7 ms** estables (tres series de `w32tm /stripchart`, también contra `10.10.10.10`), y no cambió tras `w32tm /resync` ni `/resync /force` (el servicio informa una sincronización correcta; `GetHostTimeDisabled=1`). Supera el umbral de 50 ms y afecta a los tiempos de las pruebas de Windows; no se investigó la causa. Justo después de arrancar, el SOC puede mostrar `7F7F0101`
(referencia local) hasta que elige servidor, y el primer ajuste del atacante salta
varios segundos.

### Víctima Windows

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/victima-windows"
vagrant winrm -s powershell -c 'Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { "{0} {1}" -f $_.InterfaceAlias,$_.IPAddress }'
```

El ping entrante no sirve como prueba. Usar TCP desde el SOC:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'for p in 5985 3389 445; do timeout 3 bash -c "</dev/tcp/10.10.10.21/$p" 2>/dev/null && echo "$p ABIERTO" || echo "$p sin respuesta"; done'
```

Esperado: 5985 sin respuesta (WinRM cerrado en objetivos, D-11), 3389 y 445 abiertos.
El 445 solo se abre a `10.10.10.0/24` (T-11). Vagrant sigue entrando por WinRM a
través del NAT.

### Cortafuegos de control (D-11)

Desde la red de objetivos, el atacante no alcanza nada que controle el SIEM o las
VMs: en el SOC solo responden NTP y ping, y en Windows WinRM está cerrado. Las
víctimas conservan sus servicios atacables.

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/atacante-kali"
vagrant ssh -c 'for d in "10.10.10.10 22 443 1514 1515 55000 27762" "10.10.10.21 5985 5986 47001 445 3389" "10.10.10.22 22 80"; do set -- $d; h=$1; shift; for p in "$@"; do timeout 3 bash -c "</dev/tcp/$h/$p" 2>/dev/null && echo "$h:$p ABIERTO" || echo "$h:$p cerrado"; done; done'
```

Esperado: todo `10.10.10.10` y los puertos de WinRM `cerrado`; 445 y 3389 de Windows y
22 y 80 de Linux `ABIERTO`. Medido el 2026-11-09.

Para abrirlo temporalmente:

```bash
# soc-kali-purple
vagrant ssh -c "sudo nft delete table inet d11"
# victima-windows
vagrant winrm -s powershell -c 'Remove-NetFirewallRule -Name Laboratorio-D11-WinRM'
# en ambas, para cerrarlo de nuevo
vagrant provision --provision-with cortafuegos
```

### Agente Wazuh, auditd y FIM en Linux

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/victima-linux"
vagrant ssh -c 'systemctl is-active auditd wazuh-agent; sudo grep "^status" /var/ossec/var/run/wazuh-agentd.state; sudo auditctl -l | wc -l; ls /var/log/dvwa'
cd ../soc-kali-purple
vagrant ssh -c 'sudo /var/ossec/bin/agent_control -l | grep victima-linux'
```

Esperado: dos `active`, `status='connected'`, 4 reglas de auditoría, los logs de Apache y
el agente `Active`. Justo después de reiniciar el manager puede salir `Pending` un momento.

`deploy-dvwa.sh` recrea el contenedor y reinicia la base de datos de DVWA.

### Agente Wazuh y Sysmon en Windows

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/victima-windows"
vagrant winrm -s powershell -c 'Get-Service Sysmon64,WazuhSvc | ForEach-Object { "{0}: {1}" -f $_.Name,$_.Status }; Select-String -Path "C:\Program Files (x86)\ossec-agent\wazuh-agent.state" -Pattern "^status" | ForEach-Object { $_.Line }'
cd ../soc-kali-purple
vagrant ssh -c 'sudo /var/ossec/bin/agent_control -l | grep victima-windows'
```

Esperado: ambos servicios `Running`, `status='connected'` y el agente `Active`.

Los eventos sin regla (como un `notepad.exe` normal) no aparecen en `alerts.json`. Para
verlos hay que activar `logall_json` un momento y dejarlo como estaba: `archives.json`
crece rápido y el disco del host es limitado.

Si se reconstruye solo el SOC, los agentes pierden su clave. Con el SOC arriba, ejecutar
`vagrant provision --provision-with agente` en `victima-windows` y en `victima-linux`;
el script pide una clave nueva si no conecta. Este caso aún no se ha probado. En Linux
hay que abrir antes la salida por el NAT: el provisioner usa `apt-get`.

La salida de los provisioners de Windows mezcla UTF-16: `grep` la trata como binaria.
Guardarla en un fichero y leerla con `tr -d '\000'`.

### Reglas propias (Fase 3)

Las reglas viven en `soc-kali-purple/provision/config/local_rules.xml`. Para
desplegarlas tras editarlas:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant provision --provision-with reglas
```

El provisioner valida el fichero con `wazuh-analysisd -t` antes de reiniciar el manager:
si una regla está mal, falla sin dejar el manager parado. Para probar una regla con un
evento real (siempre con `timeout`, `wazuh-logtest` espera entrada indefinidamente):

```bash
vagrant ssh -c 'L=$(sudo grep "\"signature_id\":2010937" /var/log/suricata/eve.json | tail -1); echo "$L" | sudo timeout 20 /var/ossec/bin/wazuh-logtest 2>&1 | grep -E "id:|level:|mitre.id"'
```

Para guardar el resultado como evidencia, `lab/logtest-evidencias.sh T-NN ...` toma el
`full_log` de `evidencias/T-NN/primera-alerta.json`, lo pasa por `wazuh-logtest` en el SOC
y escribe `evidencias/T-NN/logtest.txt` (por defecto T-03, T-05, T-10, T-12 y T-13; requiere
el SOC encendido y `vagrant` fuera del sandbox de Claude Code). No sirve para Windows ni
para syscheck/FIM.

Esperado (T-01): `id: '100101'`, `level: '7'` y `mitre.id: '['T1046']'`. Necesita un
escaneo previo para que exista el evento.

**Modo línea base (`RULES_MODE=baseline`):** despliega `local_rules.xml` sin las 14
reglas del catálogo (solo un marcador inerte, `100199`), para medir la detección
con el ruleset de serie:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
RULES_MODE=baseline vagrant provision --provision-with reglas
vagrant ssh -c 'sudo grep -c "<rule id=" /var/ossec/etc/rules/local_rules.xml'   # 1 (el marcador)
# volver a desplegar el catálogo completo:
vagrant provision --provision-with reglas
vagrant ssh -c 'sudo grep -c "<rule id=" /var/ossec/etc/rules/local_rules.xml'   # 14
```
El Vagrantfile declara `env: { "RULES_MODE" => ENV["RULES_MODE"] || "final" }` en
el provisioner `reglas`: Vagrant no reenvía variables de entorno del host a los
provisioners `shell` salvo que se declaren así.

Herramientas para las pruebas (en `soc-kali-purple/herramientas/`, versionadas):

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
# Firmas de Suricata y alertas de Wazuh en una ventana, y primera alerta de una regla
vagrant ssh -c 'sudo python3 /vagrant/herramientas/resumen-alertas.py 2026-11-09T05:15:00+00:00 2026-11-09T05:18:00+00:00 --regla 31151'
# Alertas de una regla en el indexer (lo que ve el dashboard), sin mostrar la clave
vagrant ssh -c 'sudo bash /vagrant/herramientas/consulta-indexer.sh 31151 2026-11-09T05:15:00+00:00 3'
# Datos de los paneles del TFM (técnicas MITRE, reglas propias, niveles) en una ventana
vagrant ssh -c 'sudo bash /vagrant/herramientas/resumen-paneles.sh 2026-11-09T00:00:00+00:00 2026-11-09T09:00:00+00:00'
```

### Paneles del dashboard (Task 27)

El provisioner `paneles` importa `soc-kali-purple/provision/config/paneles-tfm.ndjson`
(dashboard «TFM · Matriz de detección» y sus paneles) por la API de objetos guardados. Se
importa sin cabecera de tenant: va al tenant por defecto, el global. Con
`securitytenant: global` el import se rechaza por permisos.

**En una instalación nueva** (sin ninguna alerta indexada todavía) el `index-pattern`
`wazuh-alerts-*` no existe —no se crea solo con que haya índices que coincidan, hay que
crearlo como objeto guardado— y el import fallaba con `missing_references`, lo que además
hacía que Vagrant abortara el resto de la cadena de provisioners (`colas` nunca llegaba a
aplicarse). Corregido el 2026-11-16: el provisioner crea primero ese `index-pattern`
(`POST /api/saved_objects/index-pattern/wazuh-alerts-*`, idempotente) y luego importa.
También se declaró `colas` antes que `paneles` en el Vagrantfile, para que un fallo de
`paneles` por cualquier otro motivo no vuelva a dejar la cola sin ampliar.

Para exportarlos tras modificarlos en la interfaz (y versionar el cambio):

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'P=$(sudo tar -O -xf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt | grep -A1 "indexer_username: .admin." | sed -n "s/.*indexer_password: .\(.*\)./\1/p"); curl -sk -u "admin:$P" -H "osd-xsrf: true" -H "Content-Type: application/json" -X POST https://127.0.0.1/api/saved_objects/_export -d "{\"objects\":[{\"type\":\"dashboard\",\"id\":\"tfm-matriz-deteccion\"}],\"includeReferencesDeep\":true}"' > export.ndjson
```

### Rendimiento bajo carga (Task 28)

Ráfaga de cinco pruebas en paralelo con muestreo del SOC; análisis en `eval/rendimiento.md`:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant"
bash ../../evidencias/rendimiento/rafaga.sh /ruta/de/salida
```

- **nmap desde el atacante, siempre con `-n`.** El `resolv.conf` de `atacante-kali` recibe
  por DHCP del NAT los DNS del host, que `aislamiento` bloquea: sin `-n`, nmap se queda
  colgado en la resolución inversa.
- **No lanzar dos `vagrant ssh` a la vez contra la misma VM**: uno de ellos falla. Hay que
  escalonarlos unos segundos.
- **Pérdida de eventos:** si `ossec.log` del SOC muestra `message queue is full`, el
  logcollector está perdiendo líneas. La cola se dimensiona con el provisioner `colas`
  (`logcollector.queue_size=16384`). Para comprobarlo:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'sudo grep -i "queue is full" /var/ossec/logs/ossec.log | tail -3; sudo grep -E "^(events_received|events_dropped|event_queue_usage)" /var/ossec/var/run/wazuh-analysisd.state'
vagrant ssh -c 'sudo grep -E "capture.kernel_(packets|drops) " /var/log/suricata/stats.log | tail -2'
```

### Controles benignos (Task 26)

Procedimiento completo y resultados en `evidencias/CTRL/README.md`. Tras cada control,
revisar su ventana con `resumen-alertas.py` (FP = alerta de nivel ≥ 7 o regla del catálogo,
spec D-19). Lo que cambia temporalmente en las VMs y cómo se deshace:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant"
# CTRL-01: clave temporal del SOC autorizada en victima-linux
(cd soc-kali-purple && vagrant ssh -c 'ssh-keygen -q -t ed25519 -N "" -C ctrl01-admin -f ~/.ssh/ctrl01 && cat ~/.ssh/ctrl01.pub')
(cd victima-linux && vagrant ssh -c "echo '<clave pública>' >> ~/.ssh/authorized_keys")
(cd soc-kali-purple && vagrant ssh -c 'ssh -i ~/.ssh/ctrl01 -o StrictHostKeyChecking=accept-new vagrant@10.10.10.22 "uptime; df -h /"')
# limpieza
(cd victima-linux && vagrant ssh -c 'sed -i "/ctrl01-admin/d" ~/.ssh/authorized_keys')
(cd soc-kali-purple && vagrant ssh -c 'rm -f ~/.ssh/ctrl01 ~/.ssh/ctrl01.pub; ssh-keygen -R 10.10.10.22')
# CTRL-04: rutas temporales para que el DNS a 1.1.1.1/8.8.8.8 pase por lab-objetivos (Zeek)
(cd victima-linux && vagrant ssh -c 'sudo ip route add 1.1.1.1/32 via 10.10.10.10 dev eth2; sudo ip route add 8.8.8.8/32 via 10.10.10.10 dev eth2')
(cd victima-linux && vagrant ssh -c 'sudo ip route del 1.1.1.1/32; sudo ip route del 8.8.8.8/32')
```

CTRL-02 y CTRL-03 se ejecutan en `victima-windows` con los scripts de `evidencias/CTRL/`
copiados a `C:\lab` (`powershell.exe -NoProfile -File C:\lab\<script>.ps1`); borrar
`C:\lab` al terminar. `wazuh-logtest` no sirve para eventos de Windows: el socket de
logtest los decodifica como `json` aunque se indique `log_format: eventchannel`, así que
las reglas de Windows se verifican en la VM, con un caso positivo y otro negativo.

## 5. Recuperación

### Tras un apagado brusco

```bash
VBoxManage list runningvms
VBoxManage showvminfo soc-kali-purple --machinereadable | grep VMState=
journalctl --list-boots --no-pager | tail -4
journalctl -b -1 -n 20 --no-pager
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple" && vagrant up
```

Después repetir la sección 4 en cada máquina. Si una instalación en curso no
terminó, relanzar su provisioner.

### Apagar las máquinas

Las máquinas Kali no se apagan con `vagrant halt`, `sudo poweroff` ni
`systemctl poweroff`: el apagado de systemd se queda parado de forma indefinida
(ver sección 7). Se apagan con un power off directo:

| Máquina         | Comando                                      |
| --------------- | -------------------------------------------- |
| soc-kali-purple | Parar Wazuh y los sensores, y después `vagrant halt --force` |
| atacante-kali   | `vagrant halt --force`                       |
| victima-linux   | `vagrant halt`                               |
| victima-windows | `vagrant halt`                               |

El power off equivale a desconectar la VM. En el SOC hay que cerrar Wazuh y los
sensores antes y comprobar que se han parado: la salida debe listar los cinco
servicios como `inactive`:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant/soc-kali-purple"
vagrant ssh -c 'sudo systemctl stop wazuh-dashboard wazuh-manager wazuh-indexer zeek suricata; sync; systemctl is-active wazuh-manager wazuh-indexer wazuh-dashboard zeek suricata'
vagrant halt --force
```

Apagado completo, en orden inverso al arranque:

```bash
cd "$(git rev-parse --show-toplevel)/lab/vagrant"
(cd atacante-kali && vagrant halt --force)
(cd victima-windows && vagrant halt)
(cd victima-linux && vagrant halt)
(cd soc-kali-purple && vagrant ssh -c 'sudo systemctl stop wazuh-dashboard wazuh-manager wazuh-indexer zeek suricata; sync; systemctl is-active wazuh-manager wazuh-indexer wazuh-dashboard zeek suricata'; vagrant halt --force)
```

### VM colgada en `stopping`

Si `vagrant halt` no termina, el estado confirma el cuelgue:

```bash
VBoxManage showvminfo <vm> --machinereadable | grep VMState=
```

Con `VMState="stopping"` durante más de 2 minutos, parar solo esa VM. Equivale a
desconectarla, así que después hay que repetir la verificación de la sección 4:

```bash
VBoxManage startvm <vm> --type emergencystop
```

Si no responde, localizar su proceso y matar solo ese PID:

```bash
pgrep -af "VBoxHeadless.*<vm>"
kill -TERM <pid>     # si sigue viva tras 15 s: kill -KILL <pid>
```

Evitar `pkill -9 -f VBoxHeadless` y `pkill -9 -f VirtualBoxVM`: afectan a todas las
VMs del host, incluidas las ajenas al laboratorio. Son el último recurso.

### Descarga de una box interrumpida

Basta con repetir `vagrant up`: retoma el parcial de `~/.vagrant.d/tmp/`.
Progreso:

```bash
ls -la ~/.vagrant.d/tmp
vagrant box list
```

La box de Windows (versión 2607.1.0) mide 13 775 463 279 bytes.

### Restaurar un snapshot

```bash
vagrant snapshot restore base-limpia --no-provision
```

Los snapshots `base-limpia` actuales incluyen Wazuh y DVWA inicializada.

## 6. Pruebas del motor de métricas

```bash
python3 -m pytest eval/tests -q
python3 -m eval.confusion_matrix
python3 -m eval.matriz_deteccion   # tablas de docs/matriz_de_deteccion.md
```

## 7. Problema conocido: apagado de las VMs Kali

Reproducido en `atacante-kali`. Después de `Unmounted vagrant.mount`, el apagado no
avanza: pasados 200 segundos sigue igual. La VM no está congelada (responde a ping,
CPU al 0 %). systemd mantiene 52 trabajos en `waiting` y ninguno en `running`, con
`local-fs.target` retenido por `systemd-binfmt.service`.

La causa exacta no está determinada. La investigación se detuvo al adoptar el power
off directo. La prueba solo se hizo en `atacante-kali`; en el SOC solo se observó
el cuelgue de VirtualBox de la sección 5.

Verificado el 2026-11-05: `vagrant halt --force` apagó `atacante-kali` en 3 segundos
y la secuencia del SOC tardó 8 en total. Tras arrancar, Wazuh quedó activo y el
indexer en verde. Es una sola prueba en el SOC: si vuelve a quedarse en `stopping`,
usar la parada de emergencia de la sección 5.

## 8. Orquestador de pruebas reproducibles

Automatiza lo que antes era manual: vectores de ataque, línea base, registro en
`eval/resultados.csv` y medición de carga. Diseño completo en
`docs/superpowers/specs/2026-11-15-orquestador-pruebas-soc-design.md` y plan de
implementación en `docs/superpowers/plans/2026-11-15-orquestador-pruebas-soc.md`.

### Carpeta de ataques compartida

`lab/attacks/` se monta como `/vagrant-attacks` (Linux/Kali) o `C:\vagrant-attacks`
(Windows) en `atacante-kali`, `victima-linux` y `victima-windows`, vía
`config.vm.synced_folder` en cada Vagrantfile. Todo script de esa carpeta carga
`lib.sh`/`lib.ps1`, que aborta si el destino no está en `10.10.10.0/24` (D-21).

Verificación tras `vagrant reload`/`vagrant up` en cualquiera de las tres VMs:

```bash
cd lab/vagrant/atacante-kali   # o victima-linux
vagrant ssh -c 'ls /vagrant-attacks/lib.sh && echo MONTADO'
vagrant ssh -c 'source /vagrant-attacks/lib.sh; guardar_destino "10.10.10.22" && echo OK; guardar_destino "8.8.8.8"'
```
```bash
cd lab/vagrant/victima-windows
vagrant winrm -s powershell -c 'Test-Path C:\vagrant-attacks\lib.ps1'
vagrant winrm -s powershell -c '. C:\vagrant-attacks\lib.ps1; Assert-DestinoLaboratorio -Destino "10.10.10.100"; "OK"'
```
Esperado: `MONTADO`/`True`, `OK` para el destino válido, y el mensaje `ABORTADO: ...`
(código de salida 1, sin seguir ejecutando) para un destino fuera del laboratorio.

### Orquestación (`lab/lib/comun.sh`)

Reemplaza el aviso manual "no lanzar dos `vagrant ssh` simultáneos contra la misma
VM" (sección 4, Suricata) por una cola real: `ssh_vm <maquina> "<comando>"` y
`winrm_vm <maquina> "<comando>"` serializan el acceso a cada VM con `flock`, en vez
de prohibirlo a mano.

```bash
source lab/lib/comun.sh
ssh_vm atacante-kali 'hostname'
winrm_vm victima-windows 'hostname'
```
Dos llamadas simultáneas a la misma VM se encolan en vez de chocar (verificado:
una invocación de 5 s y otra de 1 s lanzadas con 1 s de diferencia terminan en
orden, no en paralelo).

### Registro automático en resultados.csv (`eval/registrar.py`)

Reemplaza la escritura a mano de la fila del CSV. Dos pasos: primero
`resumen-alertas.py --resumen-json` en el SOC (vuelca todas las alertas de la
ventana en JSON), luego `eval.registrar` en el host decide VP/FP/VN/FN
(`eval/criterios.py`) y añade la fila:

```bash
cd lab/vagrant/soc-kali-purple
vagrant ssh -c 'sudo python3 /vagrant/herramientas/resumen-alertas.py <t_attack> --resumen-json /tmp/resumen.json'
vagrant ssh -c 'sudo cat /tmp/resumen.json' > /tmp/resumen.json
cd ../../..
python3 -m eval.registrar T-01 final <t_attack> --resumen-json /tmp/resumen.json --csv runs/<fecha>/resultados.csv --sensor suricata
```
Para T-14 (respuesta, no detección): `--resumen-json - --t-alert <marca>`.

**Nota sobre `alerts.json`:** Wazuh rota este fichero; las ventanas de más de
unos días de antigüedad (p. ej. las del 2026-11-09 usadas como ejemplo en
este runbook) ya no están disponibles. Para verificar el flujo con datos
reales, usar una ventana reciente (`date -u -d "-10 minutes" -Is`).

### Vectores de ataque (`lab/attacks/`)

Un script por prueba (D-21). Se lanzan con `ssh_vm`/`winrm_vm`
(`lab/lib/comun.sh`) desde la VM correspondiente:

```bash
cd lab/vagrant/atacante-kali
source ../../lib/comun.sh
ssh_vm atacante-kali 'sudo bash /vagrant-attacks/T-01.sh 10.10.10.22'
ssh_vm atacante-kali 'bash /vagrant-attacks/T-02.sh 10.10.10.22'
ssh_vm atacante-kali 'bash /vagrant-attacks/T-03.sh 10.10.10.22'
```

**Active Response (T-03, T-12, T-14) ya está desplegado** desde la Fase 3
original (provisioner `active-response`, reglas `100103`/`100113`): no hace
falta volver a desplegarlo. Al disparar `100103`, `victima-linux` bloquea de
verdad al atacante con `nftables` (tabla `ip filter`, cadenas `INPUT` y
`FORWARD`). Retirarlo:

```bash
cd lab/vagrant/victima-linux
vagrant ssh -c 'sudo bash -s' < ../../attacks/retirar-bloqueo.sh   # o con la IP como argumento si no es 10.10.10.100
```
Wazuh no repite el bloqueo para el mismo origen mientras considere activo el
anterior (hasta 600 s), aunque la regla nftables ya se haya borrado a mano:
no asumir que un segundo disparo de `100103` sin corte visible significa que
la regla dejó de funcionar.

**T-12 (regla 100113, origen Zeek) no bloquea de verdad**, aunque
`active-responses.log` registre "Host Blocked": el binario `firewall-drop`
falla con `Cannot read 'srcip' from data or invalid IP format` porque Zeek
anida la IP en `data.id.orig_h` (D-18), no en un campo `srcip` reconocido.
Limitación conocida del laboratorio, no de este plan: no hay nada que
retirar tras T-12.

```bash
cd lab/vagrant/atacante-kali
source ../../lib/comun.sh
ssh_vm atacante-kali 'sudo bash /vagrant-attacks/T-10.sh'      # local en victima-linux: usar ssh_vm victima-linux
ssh_vm atacante-kali 'sudo bash /vagrant-attacks/T-11.sh 10.10.10.21'
ssh_vm atacante-kali 'sudo bash /vagrant-attacks/T-12.sh 10.10.10.10'
ssh_vm atacante-kali 'bash /vagrant-attacks/T-14.sh 10.10.10.22'   # tras T-03.sh; mide la contención real (T-03, no T-12)
```

**T-09 (`lab/attacks/T-09.ps1`):** un primer intento de generarlo quedó
bloqueado por el clasificador de contenido de la plataforma al ejecutar
este plan de forma asistida; reintentado con éxito el 2026-11-16. Dispara
`100115` (2 alertas); `dump_existe=False` (bloqueado por PPL+Defender,
D-17), igual que el histórico — ver
`docs/superpowers/plans/2026-11-15-orquestador-pruebas-soc.md`, Task 9.

### Diagramas del Capítulo 5 y memoria en .docx

- `docs/memoria/figuras/generar_diagramas.py`: genera en PNG la topología (Figura 5.1) y el flujo de telemetría (Figura 5.3) con los datos de los
  `Vagrantfile`. Requiere `rsvg-convert`; no necesita las VMs.
- `docs/memoria/montar_docx.py`: monta `entregables/memoria-tfm.docx` sobre la plantilla oficial (`recursos/06_...docx`): portada, Resumen y Abstract, índices,
  capítulos 1 a 9, referencias (`docs/memoria/10-referencias.md`) y anexos A a D. Solo usa la biblioteca estándar. Omite las notas de revisión. `entregables/` no se versiona.

```bash
cd "$(git rev-parse --show-toplevel)"
python3 -I docs/memoria/figuras/generar_diagramas.py      # si cambian los datos de la topología
python3 -I docs/memoria/figuras/generar_figuras.py        # Figura 5.2 (desfase horario, lee evidencias/hora/) y figuras del capítulo 6
python3 -I docs/memoria/anexos/generar_anexos.py          # anexos A-D
python3 -I docs/memoria/montar_docx.py                    # memoria en .docx
```

Los índices del .docx son campos de Word: al abrirlo, aceptar «actualizar campos» (o Ctrl+A y F9) para que aparezcan los números de página.

### Figuras del Capítulo 6 (`docs/memoria/figuras/generar_figuras.py`)

Genera en PNG (1800 px de ancho) la Figura 5.2 (desfase horario; lee `evidencias/hora/desfase-horario-2026-11-09.txt`) y las Figuras 6.1 (tiempo de detección por prueba), 6.2 (recursos del SOC) y 6.3 (variabilidad entre
ejecuciones) en `docs/memoria/figuras/`, a partir de `eval/resultados.csv`, `runs/` (si existe) y las cifras de `eval/rendimiento.md`. Solo
usa la biblioteca estándar de Python y `rsvg-convert` (paquete `librsvg`); no necesita las VMs.

```bash
cd "$(git rev-parse --show-toplevel)"
python3 -I docs/memoria/figuras/generar_figuras.py
```

### Intervalos exactos del Capítulo 6 (`docs/memoria/intervalos_exactos.py`)

Imprime en Markdown la Tabla 6.3: intervalos de confianza exactos del 95 % (Clopper–Pearson) de la sensibilidad y de la tasa de falsos positivos de la ejecución de referencia y de la última carpeta de `runs/`,
por fase y sin sumar ejecuciones. Solo biblioteca estándar. Si cambian los datos, se vuelve a pegar la salida en `docs/memoria/06-resultados-y-discusion.md`.

```bash
cd "$(git rev-parse --show-toplevel)"
python3 -I docs/memoria/intervalos_exactos.py
```

### Sensibilidad alternativa de la línea base (`docs/memoria/sensibilidad_alternativa.py`)

Cuenta, para cada carpeta de `runs/`, cuántas pruebas habrían cumplido la línea base con la regla esperada (criterio actual), con una alerta de nivel ≥ 7 con la técnica exacta y con la técnica padre
(apartado 6.1). Lee `runs/<ejecución>/T-NN-linea_base-resumen.json`; sin `runs/` (no se versiona) termina avisando. Solo biblioteca estándar y `eval/criterios.py`.

```bash
cd "$(git rev-parse --show-toplevel)"
python3 -I docs/memoria/sensibilidad_alternativa.py
```

### Tabla de variabilidad del Capítulo 6 (`docs/memoria/tabla_variabilidad.py`)

Imprime en Markdown la Tabla 6.7 (media, desviación típica, coeficiente de variación y rango del tiempo de detección por prueba entre la ejecución de referencia y las repeticiones de
`runs/`). Solo biblioteca estándar. Si cambian los datos, se vuelve a pegar la salida en `docs/memoria/06-resultados-y-discusion.md`.

```bash
cd "$(git rev-parse --show-toplevel)"
python3 -I docs/memoria/tabla_variabilidad.py
```

### Anexos de la memoria (`docs/memoria/anexos/generar_anexos.py`)

Genera los anexos A (capturas), B (reglas de detección), C (resultados) y D (mapeo NIST) en `docs/memoria/anexos/` a
partir de las fuentes del repositorio (`eval/resultados.csv`, `runs/`, `local_rules.xml`, las capturas de `evidencias/` y
`docs/mapeo_nist_csf.md`). No necesita las VMs. `runs/` no se versiona: si no existe, el Anexo C omite las repeticiones.

```bash
cd "$(git rev-parse --show-toplevel)"
python3 -I docs/memoria/anexos/generar_anexos.py
```

### Capturas del dashboard (`lab/capturar-dashboard.sh`)

Genera `evidencias/T-NN/captura-dashboard.png`: Discover de `wazuh-alerts-*` filtrado por
`rule.id` y por la ventana de la prueba (t_attack −1 min … +5 min, en UTC). Lanza Chrome
sin interfaz con `--remote-debugging-port=9222` y lo maneja por Chrome DevTools Protocol
desde `lab/capturas/cdp.mjs` (Node ≥ 22, sin dependencias). Las credenciales van en el
entorno y no se escriben en disco:

```bash
export WAZUH_USER=admin WAZUH_PASS="$(sed -n "s/^ *indexer_password: '\(.*\)'$/\1/p" lab/vagrant/wazuh-passwords.local.txt | head -1)"
./lab/capturar-dashboard.sh runs/<fecha> [T-01 T-02 ...]
```

El indexer solo conserva lo que generó el laboratorio actual: hay que indicar el `runs/`
cuyas alertas siguen ahí (si se reconstruyó el SOC, solo valen ejecuciones posteriores).
Sin pruebas explícitas captura las de ataque (filtro por regla), los controles (todas las alertas de su ventana, por nivel) y el dashboard `tfm-matriz-deteccion`; también acepta `CTRL-01`, `paneles`, etc. Fuera del
sandbox de Claude Code. Si Chrome no arranca como root o en un contenedor, `CHROME_FLAGS=--no-sandbox`.

### Orquestador (`lab/run.sh`)

Ejecuta las 14 pruebas y los 4 controles por script y registra el resultado
en `runs/<fecha>/resultados.csv`, sin tocar `evidencias/` ni
`eval/resultados.csv` (el histórico). El directorio de ejecución (`$2`) es
el mismo para todos los subcomandos; para `controles`, la fase va en `$3`:

```bash
cd "$(git rev-parse --show-toplevel)"
./lab/run.sh up                                          # `vagrant up` en las 4 VMs (SOC primero); no las destruye ni las reconstruye
./lab/run.sh baseline runs/<fecha>                        # RULES_MODE=baseline + las 14 pruebas
./lab/run.sh final runs/<fecha>                           # reglas completas + las 14 pruebas
./lab/run.sh controles runs/<fecha> linea_base            # CTRL-01..04 en modo baseline
./lab/run.sh controles runs/<fecha> final                 # CTRL-01..04 en modo final
./lab/run.sh informe runs/<fecha>                         # matriz de confusión + comparación con el histórico
./lab/run.sh todo                                         # las seis anteriores, en orden, en un runs/ nuevo
```

Cada subcomando reutiliza el mismo `runs/<fecha>/resultados.csv` si se le
pasa el mismo directorio; si se omite, crea uno nuevo con la fecha UTC
actual. `informe` genera `matriz-confusion.txt` (vía
`python3 -m eval.confusion_matrix <csv>`, que ahora acepta una ruta) y
`informe-comparacion.md` (diferencias de `detected` frente al histórico).

**Margen de la ventana de medición:** `medir()` consulta las alertas
`t_attack - 5s` en adelante y espera 10 s antes de preguntar, porque la
alerta de T-12/T-13 (basada en Zeek) puede tardar varios segundos en llegar
a `alerts.json` (confirmado: ~6-8 s). Sin esa espera, el resultado es un FN
falso aunque la regla sí haya disparado.

**Carpeta sincronizada del SOC:** `lab/attacks/` también se monta en
`soc-kali-purple` (`/vagrant-attacks`), porque CTRL-01 se lanza desde ahí
(`10.10.10.10` → `victima-linux`). Requiere `sshpass` instalado en el SOC
(`sudo apt-get install -y sshpass`; ya hecho el 2026-11-15).

**Limitaciones verificadas de punta a punta (ejecución real, 2026-11-16):**
- Comparado con `eval/resultados.csv`: coincide en todo salvo `CTRL-02`
  línea base (el fichero `__PSScriptPolicyTest_*.ps1` de PowerShell no se
  reescribe en cada sesión, a diferencia de lo documentado el 2026-11-09;
  no es un defecto de los scripts).
- El criterio automático de controles benignos no filtra ruido no
  atribuible a la actividad del control (D-19 exige esa atribución):
  revisar a mano cualquier fila `FP` antes de aceptarla.
