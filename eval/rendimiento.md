# Rendimiento del SOC bajo carga (Task 28)

Pregunta: ¿el SOC «ligero» (una VM de 4 vCPU y 8 GB) sigue detectando cuando varias técnicas
llegan a la vez, o pierde eventos (FN por saturación, Review Focus #4)? Medido el
2026-11-09. Horas en UTC. Evidencias en `evidencias/rendimiento/`.

## Método

1. **Reposo:** `vmstat`, `free`, procesos, contadores de Suricata (`stats.log`), estado de
   `wazuh-analysisd` y búfer de los agentes (`reposo.txt`).
2. **Ráfaga:** cinco pruebas del catálogo lanzadas a la vez, una por sensor, con el mismo
   vector que en la Fase 3 (`rafaga.sh`):

   | Prueba | Vector | Sensor | Regla |
   |--------|--------|--------|-------|
   | T-01 | `nmap -n -sS -p- -T4 10.10.10.22` | Suricata | `100101` |
   | T-02 | `nikto -h http://10.10.10.22 -maxtime 120s` | log web | `31151` |
   | T-06 | `powershell -EncodedCommand` (carga benigna) | Sysmon | `92057` |
   | T-10 | `sudo cat /etc/shadow` | auditd | `100111` |
   | T-13 | 30 MB a `10.10.10.100:4444` | Zeek | `100114` |

   Se excluyen T-03 y T-12, porque sus reglas activan Active Response (`firewall-drop`) y
   cortarían al atacante en mitad de la ráfaga. Durante unos 200 s se toma una muestra del
   SOC cada 5 s.
3. **Verificación:** primera alerta de cada regla, descartes de Suricata y de
   `analysisd`, avisos de cola en `ossec.log` y búfer de los agentes.

## Resultados

| | Reposo | Ráfaga, intento 2 (cola 1024) | Ráfaga, intento 3 (cola 16384) |
|---|---|---|---|
| CPU del SOC (us+sy, máx.) | 2 % | 56 % | 47 % |
| Memoria usada (máx.) | 4,4 GB de 7,9 | 4,6 GB | 4,8 GB |
| Memoria disponible (mín.) | 3,5 GB | 3,3 GB | 3,2 GB |
| Eventos recibidos por `analysisd` | — | 152 537 | 157 240 |
| Eventos descartados por `analysisd` | 0 | 0 | 0 |
| Paquetes de Suricata / descartes del kernel | — | 168 262 / 532 (0,3 %) | 168 820 / 3 443 (2,0 %) |
| Aviso «message queue is full» del logcollector | no | **sí (08:38:28)** | no |
| Búfer de los agentes (`msg_buffer`) | 0 | — | 0 |
| Pruebas detectadas | — | **4 de 5 (T-13 FN)** | **5 de 5** |

Antes del intento 3 la CPU en reposo era del 17 %, no del 2 %: el provisioner `colas`
acababa de reiniciar el manager, y syscheck y modulesd estaban repitiendo sus escaneos.

### Tiempo de detección bajo carga (intento 3)

| Prueba | MTTD aislada (fase final) | MTTD en la ráfaga |
|--------|---------------------------|-------------------|
| T-01 | 1,2 s | 0,7 s |
| T-02 | 1,2 s | 2,5 s |
| T-06 | 1,3 s | 2,4 s |
| T-10 | 1,2 s | 1,5 s |
| T-13 | 8,2 s | 8,9 s |
| **Media** | **2,6 s** | **3,2 s** |

`python3 -m eval.confusion_matrix`, fase `carga`: VP=5, FN=0, MTTD 3,21 s.

## Hallazgo: FN por saturación del logcollector

En el intento 2, T-13 no generó `100114`, aunque Zeek registró el flujo completo
(`orig_bytes 31457280`) y `wazuh-logtest` confirma que esa línea dispara la regla. A la
misma hora, `ossec.log` del manager registró:

```
wazuh-logcollector: WARNING: Target 'agent' message queue is full (1024). Log lines may be lost.
```

El logcollector del manager lee `eve.json` de Suricata y los logs de Zeek. Con
`nmap -p-` (65 535 conexiones registradas por los dos sensores) más nikto, su cola de
salida, de 1024 mensajes por defecto, se llenó y se perdió la línea de la exfiltración.
`analysisd` no descartó nada: el cuello de botella es la lectura de ficheros, no el
análisis.

**Corrección:** `logcollector.queue_size=16384` en `local_internal_options.conf`, mediante
el provisioner `colas` (`55-colas.sh`). Con eso se repitió la ráfaga (intento 3): 5 de 5
detectadas y sin avisos de cola. El coste en memoria es acotado (unos 32 MB con la cola llena de líneas de 2 KB);
en las muestras no se distingue de la variación normal entre intentos (unos 200 MB).

## Conclusiones para la memoria

- **El SOC ligero sostiene la ráfaga:** la CPU no pasa del 56 %, quedan más de 3 GB libres,
  `analysisd` no descarta eventos y los agentes no acumulan cola. El MTTD medio sube de
  2,6 s a 3,2 s.
- **Con la configuración por defecto de Wazuh se pierden eventos en ráfagas:** la cola del
  logcollector del manager (1024) es el primer componente en saturarse cuando los sensores
  de red escriben mucho a la vez. Hay que dimensionarla en un despliegue con NIDS en el
  propio manager.
- **Suricata descarta paquetes en ráfagas de gran volumen** (hasta un 2 % en la
  exfiltración de 30 MB), pero ninguna detección de la ráfaga dependía de esos paquetes.
  T-13 usa Zeek por ese motivo (ver `evidencias/T-13/`).

## Limitaciones

- Es una sola ráfaga de cinco pruebas, con el tráfico de un único atacante; no es una
  prueba de capacidad sostenida.
- El `%CPU` por proceso de `ps` es la media desde que arrancó el proceso, no la instantánea;
  la CPU instantánea es la de `vmstat`.
- La carga de T-06 es benigna (`Write-Output`). La regla `92057` se basa en el patrón
  `powershell` → `powershell -EncodedCommand`, no en el contenido.
- **Intento 1, descartado:** nmap se quedó colgado en la resolución DNS inversa, porque el
  `resolv.conf` del atacante apunta a los DNS del host, que `aislamiento` bloquea. nikto no
  arrancó porque se lanzaron a la vez dos `vagrant ssh` contra la misma VM. Desde entonces
  se usa `nmap -n` y se escalonan 3 s los arranques en la misma VM. Sus evidencias se
  conservan en `intento1/`.
