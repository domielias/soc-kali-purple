# Guarda de red para los vectores de ataque en Windows (spec D-21).
function Assert-DestinoLaboratorio {
    param([Parameter(Mandatory=$true)][string]$Destino)
    if ($Destino -notmatch "^10\.10\.10\.\d+$") {
        Write-Error "ABORTADO: '$Destino' no está en la red de objetivos (10.10.10.0/24)."
        exit 1
    }
}
