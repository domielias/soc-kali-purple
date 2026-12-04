# CTRL-03: navegacion web legitima por DVWA (login y paginas estandar).
# Movido desde evidencias/CTRL/ctrl03-navegacion.ps1 (mismo contenido), con
# t_attack/fin añadidos para el contrato común de lab/attacks/.
$ErrorActionPreference = "Stop"
$base = "http://10.10.10.22"
$ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36"
"t_attack=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
$r = Invoke-WebRequest "$base/login.php" -UserAgent $ua -SessionVariable s -UseBasicParsing
$token = [regex]::Match($r.Content, "user_token.\s*value=.([0-9a-f]+)").Groups[1].Value
"GET /login.php " + $r.StatusCode
Start-Sleep -Seconds 3
$r = Invoke-WebRequest "$base/login.php" -Method Post -UserAgent $ua -WebSession $s -UseBasicParsing -Body @{username="admin"; password="password"; Login="Login"; user_token=$token}
"POST /login.php " + $r.StatusCode + " " + $(if ($r.Content -match "Logout") {"sesion iniciada"} else {"SIN sesion"})
foreach ($p in "/index.php","/instructions.php","/about.php","/dvwa/css/main.css","/dvwa/images/logo.png","/logout.php") {
  Start-Sleep -Seconds 2
  try { $r = Invoke-WebRequest "$base$p" -UserAgent $ua -WebSession $s -UseBasicParsing; "GET $p " + $r.StatusCode }
  catch { "GET $p ERROR " + $_.Exception.Response.StatusCode }
}
"fin=" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fff+00:00")
