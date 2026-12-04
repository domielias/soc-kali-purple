# D-11: WinRM es el canal de control de Vagrant; el atacante no debe alcanzarlo desde
# la red de objetivos. Se bloquea solo en 10.10.10.21: Vagrant entra por el NAT
# (reenvío de puertos a 10.0.2.15) y no se ve afectado. Una regla de bloqueo
# prevalece sobre las de permitir que crea WinRM.
#
# Reversible: Remove-NetFirewallRule -Name Laboratorio-D11-WinRM
# y se restaura con: vagrant provision --provision-with cortafuegos
$ErrorActionPreference = 'Stop'

$Nombre = 'Laboratorio-D11-WinRM'
Get-NetFirewallRule -Name $Nombre -ErrorAction SilentlyContinue | Remove-NetFirewallRule
# 5985/5986: WinRM HTTP/HTTPS; 47001: escucha interna de WS-Management.
New-NetFirewallRule -Name $Nombre -DisplayName 'Laboratorio: WinRM cerrado en objetivos (D-11)' `
    -Direction Inbound -Action Block -Protocol TCP -LocalPort 5985,5986,47001 `
    -LocalAddress 10.10.10.21 -Profile Any | Out-Null

Write-Output 'Cortafuegos D-11 aplicado: WinRM cerrado en 10.10.10.21.'
