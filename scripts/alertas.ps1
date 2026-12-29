<#
.SYNOPSIS
  Registra y resuelve alertas de los requisitos. Resolver exige la decision de una persona:
  el hook del plugin pide confirmacion cada vez que se usa -Accion resolver.
.EXAMPLE
  alertas.ps1 -Proyecto . -Accion agregar -Tipo "Contradiccion" -Gravedad REVISAR -Fuente "REQ-001:21" -Que "..." -Impacto "..." -Propuesta "..."
  alertas.ps1 -Proyecto . -Accion resolver -Id "A-001,A-002" -Decision DESCARTADA -Motivo "..."
#>
param(
    [Parameter(Mandatory)][string]$Proyecto,
    [ValidateSet('listar', 'agregar', 'resolver')][string]$Accion = 'listar',
    [string]$Tipo, [ValidateSet('BLOQUEANTE', 'REVISAR')][string]$Gravedad = 'REVISAR',
    [string]$Fuente, [string]$Que, [string]$Impacto, [string]$Propuesta,
    [string]$Id, [ValidateSet('APLICADA', 'DESCARTADA', 'MODIFICADA')][string]$Decision, [string]$Motivo
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
. "$PSScriptRoot\lib\Alertas.ps1"
if (-not (Test-Path -LiteralPath (Join-Path $Proyecto '.agente-dev'))) { throw 'El proyecto no esta preparado.' }
$lista = @(Get-Alertas $Proyecto)

if ($Accion -eq 'agregar') {
    if (-not $Tipo -or -not $Fuente -or -not $Que) { throw 'Faltan -Tipo, -Fuente o -Que.' }
    $lista += New-Alerta $lista $Tipo $Gravedad $Fuente $Que $Impacto $Propuesta
    Save-Alertas $Proyecto $lista
}
elseif ($Accion -eq 'resolver') {
    if (-not $Id -or -not $Decision -or -not $Motivo) { throw 'Faltan -Id, -Decision o -Motivo.' }
    foreach ($i in $Id -split '\s*,\s*') {
        $a = $lista | Where-Object id -eq $i | Select-Object -First 1
        if (-not $a) { throw "No existe la alerta $i." }
        $a.estado = $Decision; $a.motivo = $Motivo
    }
    Save-Alertas $Proyecto $lista
}
[pscustomobject]@{
    total = $lista.Count; bloqueantes_pendientes = @(Get-AlertasBloqueantes $Proyecto).Count
    pendientes = @($lista | Where-Object estado -eq 'PENDIENTE' | Select-Object id, gravedad, tipo, fuente, que, impacto, propuesta)
} | ConvertTo-Json -Depth 4
