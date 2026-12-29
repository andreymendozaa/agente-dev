<#
.SYNOPSIS
  Revisa los flujos de n8n exportados antes de versionarlos: JSON valido, conexiones correctas
  y sin ids de credenciales, webhooks, correos, URL de instancia ni tokens.
#>
param([Parameter(Mandatory)][string]$Carpeta)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
. "$PSScriptRoot\lib\Sensibles.ps1"
$script:fallos = 0
function Show-Fallo([string]$F, [string]$M) { $script:fallos++; Write-Output "FALLA ${F}: $M" }
$archivos = @(Get-ChildItem -LiteralPath $Carpeta -Filter *.json)
if (-not $archivos.Count) { Write-Output 'No hay flujos exportados.'; exit 1 }
foreach ($f in $archivos) {
    $t = [IO.File]::ReadAllText($f.FullName)
    try { $wf = $t | ConvertFrom-Json } catch { Show-Fallo $f.Name 'JSON no valido'; continue }
    if (-not $wf.nodes) { Show-Fallo $f.Name 'no es un flujo de n8n (sin nodes)'; continue }
    $nombres = @($wf.nodes | ForEach-Object { $_.name })
    foreach ($c in @($wf.connections.PSObject.Properties)) {
        if ($nombres -notcontains $c.Name) { Show-Fallo $f.Name "conexion desde un nodo inexistente: $($c.Name)" }
        foreach ($tipo in @($c.Value.PSObject.Properties)) { foreach ($rama in $tipo.Value) { foreach ($d in $rama) { if ($d -and $nombres -notcontains $d.node) { Show-Fallo $f.Name "conexion hacia un nodo inexistente: $($d.node)" } } } }
    }
    foreach ($n in $wf.nodes) {
        if ($n.webhookId) { Show-Fallo $f.Name "$($n.name): quita webhookId" }
        if ($n.credentials) { foreach ($k in $n.credentials.PSObject.Properties) { if ($k.Value.id) { Show-Fallo $f.Name "$($n.name): quita el id de la credencial" } } }
    }
    if ($wf.active) { Show-Fallo $f.Name 'esta marcado como activo; se versiona inactivo' }
    if ($t -match '[\w.+\-]+@(?!(?:[\w\-]+\.)*(?:example\.(?:com|org)|test)\b)[\w\-]+\.[a-zA-Z]{2,}') { Show-Fallo $f.Name 'contiene un correo; usa <<CORREO_DESTINO>>' }
    if ($t -match 'https?://(?!localhost|127\.|host\.docker\.internal)[^"<\s]*(?:n8n|trycloudflare|ngrok)') { Show-Fallo $f.Name 'contiene la URL de una instancia o tunel' }
    if ($t -match 'Bearer\s+[A-Za-z0-9._\-]{20,}' -or (Find-SecretoConfianzaAlta $t)) { Show-Fallo $f.Name 'contiene un token o secreto' }
    Write-Output "revisado $($f.Name): $(@($wf.nodes).Count) nodos"
}
if ($script:fallos) { Write-Output "$($script:fallos) problema(s)"; exit 1 }
Write-Output 'OK'; exit 0
