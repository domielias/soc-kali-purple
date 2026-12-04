# Vectores de ataque y controles benignos

Scripts versionados, uno por prueba o control (spec principal D-21). Cada
uno carga `lib.sh`/`lib.ps1` y aborta si el destino no está en
`10.10.10.0/24`. Solo usan herramientas ya elegidas para el laboratorio
(nmap, nikto, hydra, impacket-psexec, PowerShell, utilidades estándar de
Linux/Windows): no se desarrolla ninguna técnica nueva.

Se ejecutan a través de `ssh_vm`/`winrm_vm` (`lab/lib/comun.sh`), con un
solo `vagrant ssh`/`vagrant winrm` a la vez por VM. Ver
`docs/runbook-laboratorio.md` §8 para los comandos completos.

| Script | Prueba | Estado |
|---|---|---|
| T-01.sh, T-02.sh, T-03.sh | Escenario 1 | Recuperados literalmente de la bitácora |
| T-04.sh, T-05.sh | Escenario 2 (DVWA) | Reconstruidos (login CSRF + security=low) |
| T-06.ps1 | Escenario 3 | Recuperado (Base64 generado desde el texto plano) |
| T-07.sh | Escenario 3 | Reconstruido |
| T-08-linux.sh, T-08-win.ps1 | Escenario 3 | Recuperados, con `--revertir`/`-Revertir` |
| T-09.ps1 | Escenario 4 | Reconstruido (el script original no se conservó). Un primer intento de generarlo quedó bloqueado por el clasificador de contenido de la plataforma; reintentado con éxito el 2026-11-16. |
| T-10.sh, T-11.sh | Escenario 4 | Recuperados |
| T-12.sh | Escenario 5 | Reconstruido (consultas en paralelo: no hay resolutor real en el SOC) |
| T-13.sh | Escenario 5 | Recuperado |
| T-14.sh, retirar-bloqueo.sh | Respuesta | Mide la contención de T-03/AR; retira el bloqueo nftables |
| CTRL-01.sh, CTRL-04.sh | Controles | Reconstruidos |
| CTRL-02.ps1, CTRL-03.ps1 | Controles | Movidos desde `evidencias/CTRL/`, sin cambios de contenido |
| CTRL-02-negativo.ps1 | Controles | Reconstruido |

**T-09 verificado (2026-11-16):** dispara `100115` (2 alertas), `dump_existe=False`
(bloqueado por PPL+Defender, como anticipa D-17) — igual que el histórico.

**Active Response (T-03/T-14) ya bloquea de verdad** al atacante
(nftables en `victima-linux`); `retirar-bloqueo.sh` lo retira. **T-12/AR no
bloquea realmente** (el binario `firewall-drop` no lee el campo de IP que
usan las alertas de Zeek, D-18): es una limitación del laboratorio, no de
estos scripts.

> Ejecutar **solo** dentro de la red de objetivos aislada (`lab-objetivos`,
> 10.10.10.0/24, sin Internet). La guarda de red aborta cualquier uso fuera
> de ese rango, pero no sustituye la disciplina de no ejecutar estos
> scripts contra nada que no sea este laboratorio.
