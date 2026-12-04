# SMB para T-11 (T1021.002, movimiento lateral por SMB y named pipes).
# Solo desde la red de objetivos: la regla propia de Windows ("FPS-SMB-In-TCP")
# admite toda la subred local y abriría también la red de gestión y el NAT.
$ErrorActionPreference = 'Stop'

$Nombre = 'Laboratorio-SMB-In'
if (-not (Get-NetFirewallRule -Name $Nombre -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name $Nombre -DisplayName 'Laboratorio SMB (T-11)' `
        -Direction Inbound -Action Allow -Protocol TCP -LocalPort 445 `
        -LocalAddress 10.10.10.21 -RemoteAddress 10.10.10.0/24 -Profile Any | Out-Null
}

# Condición de la prueba: con cuentas locales, UAC entrega un token filtrado a las
# conexiones remotas y PsExec/smbexec no pueden crear servicios. Se desactiva el
# filtrado para que T-11 se ejecute con la cuenta local de administración.
Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' `
    -Name LocalAccountTokenFilterPolicy -Value 1 -Type DWord

Set-Service -Name LanmanServer -StartupType Automatic
Start-Service LanmanServer
Write-Output 'SMB abierto en 10.10.10.21:445 solo para 10.10.10.0/24.'
