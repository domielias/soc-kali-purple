# Diagrama de topología

Dos redes virtuales y cuatro VMs (Vagrant + VirtualBox, host de 32 GB). Direcciones y
recursos tomados de los `Vagrantfile` de `lab/vagrant/`.

```mermaid
flowchart TB
    internet(("Internet"))
    dash["Navegador del host<br/>https://192.168.56.10"]

    subgraph host["Host físico · VirtualBox · 32 GB RAM"]
        direction TB

        subgraph gestion["Red de gestión · Host-Only vboxnet0 · 192.168.56.0/24"]
            direction LR
            g_soc["soc-kali-purple<br/>192.168.56.10"]
            g_win["victima-windows<br/>192.168.56.21"]
            g_lin["victima-linux<br/>192.168.56.22"]
        end

        subgraph objetivos["Red de objetivos · Internal lab-objetivos · 10.10.10.0/24 · sin Internet"]
            direction LR
            o_soc["soc-kali-purple<br/>10.10.10.10<br/>NIC en promiscuo"]
            o_win["victima-windows<br/>10.10.10.21"]
            o_lin["victima-linux<br/>10.10.10.22<br/>DVWA"]
            o_atk["atacante-kali<br/>10.10.10.100"]
        end
    end

    dash -->|"dashboard Wazuh"| g_soc
    g_win -->|"agente Wazuh"| g_soc
    g_lin -->|"agente Wazuh"| g_soc
    o_atk -->|"tráfico de ataque"| o_win
    o_atk -->|"tráfico de ataque"| o_lin
    o_soc -.->|"Suricata y Zeek observan el segmento"| o_win
    internet -.-|"NAT de Vagrant: solo SSH/WinRM, salida cortada por el provisioner aislamiento"| host

    classDef soc fill:#dbeafe,stroke:#1d4ed8,color:#111;
    classDef vic fill:#fef3c7,stroke:#b45309,color:#111;
    classDef atk fill:#fee2e2,stroke:#b91c1c,color:#111;
    class g_soc,o_soc soc;
    class g_win,g_lin,o_win,o_lin vic;
    class o_atk atk;
```

| VM | Rol | vCPU | RAM | Red de gestión | Red de objetivos |
|---|---|---|---|---|---|
| `soc-kali-purple` | Wazuh (manager, indexer, dashboard), Suricata, Zeek, servidor NTP | 4 | 8 GB | 192.168.56.10 | 10.10.10.10 |
| `victima-windows` | Sysmon, Script Block Logging, agente Wazuh | 2 | 3 GB | 192.168.56.21 | 10.10.10.21 |
| `victima-linux` | auditd, FIM, agente Wazuh, DVWA | 2 | 2 GB | 192.168.56.22 | 10.10.10.22 |
| `atacante-kali` | Vectores de ataque (nmap, nikto, hydra, impacket) | 2 | 3 GB | — | 10.10.10.100 |

Notas:

- `atacante-kali` no tiene NIC de gestión: solo ve la red de objetivos.
- Todos los vectores de ataque se ejecutan únicamente en `lab-objetivos`.
- El cortafuegos del SOC (D-11) solo acepta NTP y ping desde la red de objetivos.
