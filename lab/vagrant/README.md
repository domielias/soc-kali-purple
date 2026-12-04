# Laboratorio SOC — Vagrant (1 directorio por máquina)

Cada máquina vive en su propio directorio con su `Vagrantfile` y su carpeta
`provision/`. Se levanta con `cd lab/vagrant/<maquina> && vagrant up`.

**Orden de arranque:** `soc-kali-purple` → `victima-linux` → `victima-windows` → `atacante-kali`

(El SOC primero, para que su manager Wazuh esté escuchando cuando los agentes de
las víctimas intenten registrarse.)

Operación, verificación, recuperación y credenciales: `docs/runbook-laboratorio.md`.

## Plano de red

Dos redes VirtualBox:

- **Gestión (Host-Only):** `192.168.56.0/24` — acceso del host al dashboard Wazuh
  y control; alcanzable desde el anfitrión.
- **Objetivos (Internal `lab-objetivos`):** `10.10.10.0/24` — segmento de combate
  **sin Internet**; por aquí viaja todo el tráfico de ataque que observan
  Suricata/Zeek.

| Máquina | Box | Gestión (Host-Only) | Objetivos (intnet `lab-objetivos`) | RAM/vCPU |
|---------|-----|---------------------|------------------------------------|----------|
| soc-kali-purple | kalilinux/rolling | 192.168.56.10 | 10.10.10.10 (promisc) | 8192/4 |
| victima-windows | gusztavvargadr/windows-11 | 192.168.56.21 | 10.10.10.21 | 3072/2 |
| victima-linux   | bento/ubuntu-22.04 | 192.168.56.22 | 10.10.10.22 | 2048/2 |
| atacante-kali   | kalilinux/rolling | (ninguna) | 10.10.10.100 | 3072/2 |

Total nominal: ~16 GB RAM / 10 vCPU sobre el host de 32 GB.

## Requisitos del host

- Vagrant ≥ 2.4 + VirtualBox ≥ 7.2.
- Plugin `vagrant-reload`: `vagrant plugin install vagrant-reload`. Instalado por el
  plan, aunque Sysmon no ha necesitado reiniciar `victima-windows`.

## Notas

- **No hay box oficial de Kali Purple:** se parte de `kalilinux/rolling` y un
  provisioner instala los metapaquetes Kali Purple del NIST CSF
  (`kali-tools-identify`, `-protect`, `-detect`, `-respond`, `-recover`).
- **Adaptador NAT de control:** Vagrant mantiene un NIC NAT (nic1) para SSH/WinRM.
  Ese NIC da salida a Internet y, a través del host, a la red de gestión, aunque
  `lab-objetivos` no tenga Internet. Desconectarlo dejaría sin `vagrant ssh`.
- **Aislamiento de `atacante-kali`:** `provision/10-aislamiento.sh` bloquea con
  nftables las conexiones nuevas por `eth0`. Para instalar paquetes:
  `vagrant ssh -c "sudo nft delete table inet aislamiento"`, y después
  `vagrant provision --provision-with aislamiento`.
- **Pendiente:** `victima-linux` y `victima-windows` conservan la salida por NAT
  (la necesitan para aprovisionarse). Hay que cerrarla antes de ejecutar los tests.
- **Espacio en disco:** la box de Windows pesa unos 13,7 GB; conviene tener unos
  45 GB libres para descarga, descompresión y copia de la VM. El SOC ocupa unos 55 GB.
