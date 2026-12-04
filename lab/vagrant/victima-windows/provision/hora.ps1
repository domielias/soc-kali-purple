# Hora común del laboratorio: UTC y NTP desde el SOC por la red de gestión.
# Ver soc-kali-purple/provision/07-hora.sh.
param([string]$Servidor = '192.168.56.10')
$ErrorActionPreference = 'Stop'

Set-TimeZone -Id 'UTC'

Set-Service -Name w32time -StartupType Automatic
Start-Service w32time
# 0x8: modo cliente. Sin otras fuentes: el SOC es la única referencia.
w32tm /config /manualpeerlist:"$Servidor,0x8" /syncfromflags:manual /update | Out-Null
if ($LASTEXITCODE -ne 0) { throw "w32tm /config devolvió $LASTEXITCODE" }
Restart-Service w32time

# Si el SOC aún no responde, w32time reintenta por su cuenta: no es un fallo del
# aprovisionamiento. Se avisa y se sale con 0 para que Vagrant no lo marque como error.
w32tm /resync /force | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Output "Aviso: sin respuesta NTP de $Servidor; w32time reintentará."
}

Write-Output "Hora: $((Get-TimeZone).Id); NTP desde $Servidor."
exit 0
