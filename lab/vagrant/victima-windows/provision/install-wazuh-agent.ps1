$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Version = '4.14.9-1'   # El agente no puede ser más nuevo que el manager.
$Manager = '192.168.56.10'
$Home_   = 'C:\Program Files (x86)\ossec-agent'
$Conf    = "$Home_\ossec.conf"
$State   = "$Home_\wazuh-agent.state"

function Wait-Connected {
    foreach ($i in 1..12) {
        Start-Sleep -Seconds 5
        if ((Test-Path $State) -and (Select-String -Path $State -SimpleMatch "status='connected'" -Quiet)) { return $true }
    }
    return $false
}

if (-not (Get-Service WazuhSvc -ErrorAction SilentlyContinue)) {
    $Msi = Join-Path $env:TEMP "wazuh-agent-$Version.msi"
    Invoke-WebRequest "https://packages.wazuh.com/4.x/windows/wazuh-agent-$Version.msi" -OutFile $Msi -UseBasicParsing

    $Firma = Get-AuthenticodeSignature $Msi
    if ($Firma.Status -ne 'Valid') { throw "Firma del MSI no valida: $($Firma.Status)" }

    $Args_ = "/i `"$Msi`" /qn WAZUH_MANAGER=$Manager WAZUH_REGISTRATION_SERVER=$Manager WAZUH_AGENT_NAME=victima-windows"
    $Proceso = Start-Process msiexec.exe -ArgumentList $Args_ -Wait -PassThru
    if ($Proceso.ExitCode -ne 0) { throw "msiexec termino con codigo $($Proceso.ExitCode)" }
}

# Canales de Sysmon, PowerShell y Defender (idempotente, canal a canal).
$Canales = 'Microsoft-Windows-Sysmon/Operational',
           'Microsoft-Windows-PowerShell/Operational',
           'Microsoft-Windows-Windows Defender/Operational'
foreach ($Canal in $Canales) {
    if (-not (Select-String -Path $Conf -SimpleMatch $Canal -Quiet)) {
        Add-Content -Path $Conf -Encoding ASCII -Value "<ossec_config><localfile><location>$Canal</location><log_format>eventchannel</log_format></localfile></ossec_config>"
    }
}

Set-Service WazuhSvc -StartupType Automatic
Restart-Service WazuhSvc

# Tras reconstruir el SOC la clave guardada deja de valer: se pide una nueva.
if (-not (Wait-Connected)) {
    Stop-Service WazuhSvc
    Clear-Content "$Home_\client.keys"
    Start-Service WazuhSvc
    if (-not (Wait-Connected)) { throw "El agente no conecta con $Manager" }
}
"Agente Wazuh conectado a $Manager."
