# Diagrama de flujo de telemetría

Recorrido de un evento desde que se genera hasta que se convierte en alerta, panel
y, en T-14, en contención.

```mermaid
flowchart LR
    subgraph atk["atacante-kali · 10.10.10.100"]
        vec["Vectores<br/>lab/attacks/T-NN"]
    end

    subgraph win["victima-windows"]
        sysmon["Sysmon<br/>+ Script Block 4104<br/>+ Defender 5001"]
        agw["Agente Wazuh"]
        sysmon --> agw
    end

    subgraph lin["victima-linux"]
        aud["auditd + FIM<br/>+ logs Apache de DVWA"]
        agl["Agente Wazuh"]
        aud --> agl
    end

    subgraph soc["soc-kali-purple"]
        direction TB
        suri["Suricata<br/>eve.json"]
        zeek["Zeek<br/>logs JSON"]
        mgr["Wazuh manager<br/>decoders + reglas<br/>local_rules.xml 1001xx"]
        alerts["alerts.json"]
        fb["Filebeat"]
        idx["Wazuh indexer"]
        dash["Wazuh dashboard<br/>paneles tfm-*"]
        ar["Active Response<br/>firewall-drop"]

        suri -->|localfile| mgr
        zeek -->|localfile| mgr
        mgr --> alerts --> fb --> idx --> dash
        mgr -.->|"100103 bloquea; 100113 sin srcip no bloquea"| ar
    end

    vec -->|"tráfico en lab-objetivos"| win
    vec -->|"tráfico en lab-objetivos"| lin
    vec -.->|"copia del tráfico, NIC en promiscuo"| suri
    vec -.->|"copia del tráfico, NIC en promiscuo"| zeek

    agw -->|"eventos"| mgr
    agl -->|"eventos"| mgr
    ar -.->|"bloqueo nftables"| lin

    res["resumen-alertas.py<br/>+ eval.registrar"]
    csv[("resultados.csv")]
    met["eval.confusion_matrix<br/>VP/FP/VN/FN, P/R/F1,<br/>MTTD y MTTR"]
    alerts --> res --> csv --> met
```

**Lectura rápida**

| Fuente | Qué aporta | Ingesta |
|---|---|---|
| Suricata (`eve.json`) | Firmas y flujos de red (T-01, T-04, T-13) | `localfile` en el manager |
| Zeek (`dns`, `conn`, `smb`…) | Metadatos de protocolo (T-11, T-12, T-13) | `localfile` en el manager |
| Sysmon + 4104 + Defender | Procesos, acceso a LSASS, PowerShell, defensas (T-06, T-08, T-09) | Agente Wazuh |
| auditd + FIM | Ejecuciones, `/etc/shadow`, cron (T-05, T-07, T-10) | Agente Wazuh |

Todas las VMs están en UTC y sincronizadas por NTP desde el SOC, para que el MTTD sea
comparable entre fuentes. Los umbrales de las reglas se expresan como regex, porque
Wazuh no compara números.
