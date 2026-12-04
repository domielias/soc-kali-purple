# CTRL-02 caso negativo: un .ps1 con nombre distinto al patrón de la regla
# 100117 debe seguir disparando 92213 (T1105), para confirmar que la
# detección se conserva. RECONSTRUIDO (evidencias/CTRL/README.md lo
# describe sin script).
"t_attack=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
"prueba negativa CTRL-02" | Out-File "$env:TEMP\ctrl02-negativo.ps1"
& powershell.exe -NoProfile -File "$env:TEMP\ctrl02-negativo.ps1"
Remove-Item "$env:TEMP\ctrl02-negativo.ps1"
"fin=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
