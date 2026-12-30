<#
.SYNOPSIS
  Tapa en la copia saneada un dato personal o interno que el extractor no reconocio, sin mover las lineas.
  No muestra el contenido de la linea. Usa el numero de linea del archivo REQ, el mismo de las citas (REQ-001:45).
.EXAMPLE
  tapar-dato.ps1 -Proyecto . -Requisito REQ-001 -Linea 45 -Tipo "nombre y correo"
#>
param(
    [Parameter(Mandatory)][string]$Proyecto,
    [Parameter(Mandatory)][ValidatePattern('^REQ-\d{3}$')][string]$Requisito,
    [Parameter(Mandatory)][ValidateRange(5, 100000)][int]$Linea,
    [Parameter(Mandatory)][ValidatePattern('^[\w\sáéíóúñ,]{3,40}$')][string]$Tipo
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
$f = @(Get-ChildItem -LiteralPath (Join-Path $Proyecto 'docs\requisitos') -Filter "$Requisito-*.md")
if ($f.Count -ne 1) { throw "No se encontro $Requisito en docs/requisitos." }
$l = [IO.File]::ReadAllText($f[0].FullName) -split "`n"
if ($Linea -gt $l.Count) { throw "$Requisito solo tiene $($l.Count) lineas." }
$marca = "<<RETIRADO: $Tipo>>"
$t = $l[$Linea - 1]
if ($t.Contains('<<RETIRADO:')) { throw 'Esa linea ya estaba tapada.' }
# Se conserva la etiqueta ("Contacto tecnico:") para que se entienda que habia.
$l[$Linea - 1] = if ($t -match '^([^:|]{1,40}:)\s*\S') { "$($Matches[1]) $marca" } else { $marca }
[IO.File]::WriteAllText($f[0].FullName, ($l -join "`n"), (New-Object Text.UTF8Encoding($false)))
Write-Output "Tapado: ${Requisito}:$Linea ($Tipo)."
