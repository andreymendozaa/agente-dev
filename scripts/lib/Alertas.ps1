# Registro de alertas: pedidos o riesgos que una persona debe revisar antes de programar.
function Get-Alertas([string]$Proyecto) {
    $f = Join-Path $Proyecto '.agente-dev\alertas.json'
    if (-not (Test-Path -LiteralPath $f)) { return @() }
    $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json
    return @($j | ForEach-Object { $_ })
}

function Get-AlertasBloqueantes([string]$Proyecto) { @(Get-Alertas $Proyecto | Where-Object { $_.gravedad -eq 'BLOQUEANTE' -and $_.estado -eq 'PENDIENTE' }) }

function New-Alerta($Lista, [string]$Tipo, [string]$Gravedad, [string]$Fuente, [string]$Que, [string]$Impacto, [string]$Propuesta) {
    [pscustomobject]@{
        id = 'A-{0:000}' -f (@($Lista).Count + 1); tipo = $Tipo; gravedad = $Gravedad; fuente = $Fuente; que = $Que
        impacto = $Impacto; propuesta = $Propuesta; estado = 'PENDIENTE'; motivo = ''; fecha = (Get-Date -Format 'yyyy-MM-dd HH:mm')
    }
}

function Save-Alertas([string]$Proyecto, $Lista) {
    $utf8 = New-Object Text.UTF8Encoding($false)
    [IO.File]::WriteAllText((Join-Path $Proyecto '.agente-dev\alertas.json'), (ConvertTo-Json @($Lista) -Depth 4), $utf8)
    $limpio = { param($x) ([string]$x -replace '[\r\n]+', ' ' -replace '\|', '/').Trim() }
    $sb = New-Object Text.StringBuilder
    $pend = @($Lista | Where-Object estado -eq 'PENDIENTE').Count
    [void]$sb.AppendLine("# Alertas de los requisitos`n`n**Pendientes: $pend de $(@($Lista).Count).** Una alerta BLOQUEANTE pendiente impide escribir codigo.`n")
    [void]$sb.AppendLine("Este archivo lo genera un script; las decisiones las toma una persona.`n`n| ID | Gravedad | Tipo | Donde | Que se pide | Que afecta | Propuesta | Estado | Motivo de la decision |`n|---|---|---|---|---|---|---|---|---|")
    foreach ($a in $Lista) { [void]$sb.AppendLine('| ' + ((@($a.id, $a.gravedad, $a.tipo, $a.fuente, $a.que, $a.impacto, $a.propuesta, $a.estado, $a.motivo) | ForEach-Object { & $limpio $_ }) -join ' | ') + ' |') }
    [void](New-Item -ItemType Directory -Force (Join-Path $Proyecto 'docs\requisitos'))
    [IO.File]::WriteAllText((Join-Path $Proyecto 'docs\requisitos\ALERTAS.md'), $sb.ToString().Replace("`r`n", "`n"), $utf8)
}
