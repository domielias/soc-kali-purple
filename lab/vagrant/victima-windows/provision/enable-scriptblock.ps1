$ErrorActionPreference = 'Stop'

# Sin esta directiva Windows no genera los eventos 4104 que necesita T-06.
$Key = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'
New-Item -Path $Key -Force | Out-Null
Set-ItemProperty -Path $Key -Name EnableScriptBlockLogging -Value 1 -Type DWord
'Script Block Logging activo.'
