$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Config = 'C:\vagrant\provision\sysmon-config.xml'
$Binary = 'C:\Windows\Sysmon64.exe'

if (Get-Service Sysmon64 -ErrorAction SilentlyContinue) {
    & $Binary -c $Config
} else {
    $Temp = Join-Path $env:TEMP 'sysmon'
    New-Item -ItemType Directory -Force -Path $Temp | Out-Null
    Invoke-WebRequest https://download.sysinternals.com/files/Sysmon.zip -OutFile "$Temp\Sysmon.zip" -UseBasicParsing
    Expand-Archive "$Temp\Sysmon.zip" -DestinationPath $Temp -Force

    $Firma = Get-AuthenticodeSignature "$Temp\Sysmon64.exe"
    if ($Firma.Status -ne 'Valid' -or $Firma.SignerCertificate.Subject -notmatch 'Microsoft') {
        throw "Firma de Sysmon no valida: $($Firma.Status)"
    }
    & "$Temp\Sysmon64.exe" -accepteula -i $Config
}
if ($LASTEXITCODE -ne 0) { throw "Sysmon termino con codigo $LASTEXITCODE" }

if ((Get-Service Sysmon64).Status -ne 'Running') { throw 'Sysmon64 no esta en ejecucion' }
"Sysmon activo: $((Get-Item $Binary).VersionInfo.ProductVersion)"
