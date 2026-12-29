<#
.SYNOPSIS
  Control del limite de tiempo. Usa la hora real del equipo, no una estimacion de la IA.
.EXAMPLE
  reloj.ps1 -Proyecto . -Accion iniciar -Minutos 120
  reloj.ps1 -Proyecto . -Accion fase -Fase 3
  reloj.ps1 -Proyecto . -Accion estado
#>
param(
    [Parameter(Mandatory)][string]$Proyecto,
    [ValidateSet('iniciar', 'fase', 'estado')][string]$Accion = 'estado',
    [ValidateRange(20, 600)][int]$Minutos = 120,
    [ValidateRange(0, 6)][int]$Fase = 0
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
$archivo = Join-Path $Proyecto '.agente-dev\reloj.json'
$utf8 = New-Object Text.UTF8Encoding($false)
# Fin de cada fase como fraccion del tiempo total (en 120 min: 10, 30, 42, 82, 97, 112, 120)
$fases = @(
    @{ N = 'Lectura segura';          Fin = 0.084 }
    @{ N = 'Plan, contrato y diseno'; Fin = 0.25 }
    @{ N = 'Base ejecutable';         Fin = 0.35 }
    @{ N = 'Construccion';            Fin = 0.684 }
    @{ N = 'Mejora de interfaz';      Fin = 0.809 }
    @{ N = 'Verificacion';            Fin = 0.934 }
    @{ N = 'Cierre';                  Fin = 1.0 }
)

if ($Accion -eq 'iniciar') {
    if (-not (Test-Path -LiteralPath $archivo)) {
        $r = [ordered]@{ inicio = (Get-Date).ToString('o'); minutos = $Minutos; fase = 0; historial = @(@{ fase = 0; minuto = 0 }) }
        [IO.File]::WriteAllText($archivo, ($r | ConvertTo-Json -Depth 4), $utf8)
    }
}
if (-not (Test-Path -LiteralPath $archivo)) { throw 'El reloj no se ha iniciado.' }
$r = [IO.File]::ReadAllText($archivo) | ConvertFrom-Json
$inicio = if ($r.inicio -is [datetime]) { $r.inicio } else { [datetime]::Parse($r.inicio, [Globalization.CultureInfo]::InvariantCulture, 'RoundtripKind') }
$min = [Math]::Round(((Get-Date) - $inicio.ToLocalTime()).TotalMinutes, 1)

if ($Accion -eq 'fase' -and $Fase -ge 2) {
    . "$PSScriptRoot\lib\Alertas.ps1"
    $bloq = @(Get-AlertasBloqueantes $Proyecto)
    if ($bloq) { throw "No se puede pasar a la fase ${Fase}: hay alertas bloqueantes sin decision ($($bloq.id -join ', ')). Revisa docs/requisitos/ALERTAS.md con la persona." }
}
if ($Accion -eq 'fase') {
    $r.fase = $Fase
    $r.historial = @($r.historial) + [pscustomobject]@{ fase = $Fase; minuto = $min }
    [IO.File]::WriteAllText($archivo, ($r | ConvertTo-Json -Depth 4), $utf8)
}

$total = $r.minutos
$finFase = [Math]::Round($fases[$r.fase].Fin * $total)
$orden = 'EN TIEMPO: continua con el plan.'
if ($min -gt $finFase) { $orden = 'ATRASADO: recorta historias P2 y luego P1; no recortes seguridad ni pruebas de P0.' }
if ($min -ge $total * 0.684 -and $r.fase -le 3) { $orden = 'CONGELAR ALCANCE: no empieces historias nuevas; cierra lo abierto y pasa a la fase 4.' }
if ($min -ge $total * 0.809 -and $r.fase -le 4) { $orden = 'SALTAR A VERIFICACION: pasa a la fase 5 con lo que ya funciona.' }
if ($min -ge $total * 0.934) { $orden = 'CERRAR YA: solo README, commit y reporte de lo pendiente.' }
if ($min -ge $total) { $orden = 'TIEMPO AGOTADO: deten el desarrollo y entrega el estado real.' }

[pscustomobject]@{
    minuto = $min; restante = [Math]::Round($total - $min, 1); total = $total
    fase = "$($r.fase) - $($fases[$r.fase].N)"; fase_debe_terminar_en_minuto = $finFase; orden = $orden
} | ConvertTo-Json
