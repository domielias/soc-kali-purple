# CTRL-02: inventario administrativo local. Movido desde
# evidencias/CTRL/ctrl02-admin.ps1 (mismo contenido), con t_attack/fin
# añadidos para el contrato común de lab/attacks/.
"t_attack=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
Get-Process | Sort-Object CPU -Descending | Select-Object -First 5 Name,Id,CPU | Format-Table -AutoSize | Out-String
Get-Service | Where-Object Status -eq Running | Measure-Object | Select-Object -ExpandProperty Count
Get-Service WazuhSvc,Sysmon64 | Format-Table Name,Status -AutoSize | Out-String
"fin=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
