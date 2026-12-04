# El NIC NAT de Vagrant da salida a Internet (Windows Update, telemetría) y, a
# través del host, a la red de gestión. Se bloquean las conexiones salientes por
# él. El cortafuegos de Windows es de estado: las respuestas a WinRM, que entra
# por el reenvío de puertos de Vagrant, siguen funcionando. DHCP (UDP 67) queda
# fuera del bloqueo para no perder la IP del NAT al renovar la concesión.
#
# Reversible: Remove-NetFirewallRule -Name Laboratorio-NAT-TCP,Laboratorio-NAT-UDP,Laboratorio-NAT-ICMP
# y se restaura con: vagrant provision --provision-with aislamiento
$ErrorActionPreference = 'Stop'

$Nat = Get-NetIPAddress -AddressFamily IPv4 | Where-Object IPAddress -like '10.0.2.*' | Select-Object -First 1
if (-not $Nat) { throw 'No se encuentra el NIC NAT (10.0.2.x).' }
$Alias = $Nat.InterfaceAlias

Get-NetFirewallRule -Name 'Laboratorio-NAT-TCP','Laboratorio-NAT-UDP','Laboratorio-NAT-ICMP' -ErrorAction SilentlyContinue |
    Remove-NetFirewallRule
$Comun = @{ Direction = 'Outbound'; Action = 'Block'; InterfaceAlias = $Alias; Profile = 'Any' }
New-NetFirewallRule @Comun -Name 'Laboratorio-NAT-TCP' -DisplayName 'Laboratorio: sin salida NAT (TCP)' -Protocol TCP | Out-Null
New-NetFirewallRule @Comun -Name 'Laboratorio-NAT-UDP' -DisplayName 'Laboratorio: sin salida NAT (UDP)' -Protocol UDP -RemotePort '1-66','68-65535' | Out-Null
New-NetFirewallRule @Comun -Name 'Laboratorio-NAT-ICMP' -DisplayName 'Laboratorio: sin salida NAT (ICMP)' -Protocol ICMPv4 | Out-Null

Write-Output "Aislamiento aplicado: sin conexiones nuevas por '$Alias'."
