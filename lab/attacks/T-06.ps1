# T-06 (T1059.001): powershell -EncodedCommand. Comando LITERAL
# (docs/bitacora.md:1000); el Base64 se genera aquí (UTF-16LE), a partir del
# texto plano confirmado por la alerta 91837 desofuscada
# (evidencias/T-06/alerta-91837.json). victima-windows no tiene SSH: este
# script se invoca por winrm_vm desde el host, no por SSH desde Kali.
. C:\vagrant-attacks\lib.ps1
Assert-DestinoLaboratorio -Destino "10.10.10.21"

$texto = Get-Content C:\vagrant-attacks\files\t06-payload.txt -Raw
$b64 = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($texto.Trim()))

# La regla 92057 exige win.eventdata.parentImage=powershell.exe: invocado
# por WinRM, el padre real es wsmprovhost.exe, así que se anida un
# powershell.exe exterior (mismo patrón ya probado en
# evidencias/rendimiento/rafaga.sh para la ráfaga de carga).
"t_attack=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
powershell.exe -NoProfile -Command "powershell.exe -NoProfile -EncodedCommand $b64"
"fin=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
