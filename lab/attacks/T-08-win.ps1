# T-08 Windows (T1562.001): Set-MpPreference + Stop-Service Sysmon64.
# LITERAL (docs/bitacora.md:1032).
param([switch]$Revertir)

if ($Revertir) {
    Set-MpPreference -DisableRealtimeMonitoring $false
    Start-Service Sysmon64
    Get-Service Sysmon64 | Select-Object Status
    exit 0
}

# La regla 100108 exige un evento Sysmon ID1 (creación de proceso) con el
# comando completo: un cmdlet ejecutado dentro de esta misma sesión no basta
# (no crea proceso nuevo), así que se anida un powershell.exe hijo, igual
# que T-06.ps1.
"t_attack=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
powershell.exe -NoProfile -Command "Set-MpPreference -DisableRealtimeMonitoring `$true"
powershell.exe -NoProfile -Command "Stop-Service Sysmon64"
"fin=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
