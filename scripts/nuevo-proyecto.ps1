<#
.SYNOPSIS
  Prepara la carpeta de un proyecto: wiki, backlog, plan, reglas, .gitignore, hook de Git y ramas main/develop.
  No sobrescribe archivos existentes.
#>
param(
    [Parameter(Mandatory)][string]$Ruta,
    [string]$Nombre
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
. "$PSScriptRoot\lib\Git.ps1"
$utf8 = New-Object Text.UTF8Encoding($false)

[void](New-Item -ItemType Directory -Force $Ruta)
$Ruta = (Resolve-Path -LiteralPath $Ruta).ProviderPath
if (-not $Nombre) { $Nombre = Split-Path $Ruta -Leaf }
if (Test-Path -LiteralPath (Join-Path $Ruta '.agente-dev')) { Write-Output "El proyecto ya estaba preparado: $Ruta"; exit 0 }
$previos = @(Get-ChildItem -LiteralPath $Ruta -Force | Where-Object Name -ne '.git').Count

$plantilla = Join-Path (Split-Path $PSScriptRoot) 'plantillas\proyecto'
$omitidos = @()
foreach ($f in Get-ChildItem -LiteralPath $plantilla -Recurse -File -Force) {
    $rel = $f.FullName.Substring($plantilla.Length + 1) -replace '(^|\\)_', '$1.'
    $dest = Join-Path $Ruta $rel
    if (Test-Path -LiteralPath $dest) { $omitidos += $rel; continue }
    [void](New-Item -ItemType Directory -Force (Split-Path $dest))
    $t = [IO.File]::ReadAllText($f.FullName).Replace('{{PROYECTO}}', $Nombre).Replace('{{FECHA}}', (Get-Date -Format 'yyyy-MM-dd')).Replace("`r`n", "`n")
    [IO.File]::WriteAllText($dest, $t, $utf8)
}
[void](New-Item -ItemType Directory -Force (Join-Path $Ruta '.agente-dev\cuarentena'))

$git = Get-Git
$notas = @()
if ($git) {
    $nuevoRepo = -not (Test-Path -LiteralPath (Join-Path $Ruta '.git'))
    if ($nuevoRepo) { & $git -C $Ruta init -q -b main; if ($LASTEXITCODE) { throw 'No se pudo iniciar Git.' } }
    & $git -C $Ruta config core.hooksPath .githooks
    if ($nuevoRepo -and $previos -eq 0) {
        if ((& $git -C $Ruta config user.name) -and (& $git -C $Ruta config user.email)) {
            & $git -C $Ruta add -A
            & $git -C $Ruta commit -q -m 'chore: estructura inicial del proyecto'
            if ($LASTEXITCODE) { throw 'Fallo el commit inicial.' }
            & $git -C $Ruta switch -q -c develop
        }
        else { $notas += 'Git no tiene user.name/user.email configurados; falta el commit inicial y crear la rama develop.' }
    }
    elseif ($previos) { $notas += 'La carpeta ya tenia archivos: revisa y confirma tu el primer commit.' }
}
else { $notas += 'Git no esta instalado; no se creo el repositorio.' }
if ($omitidos) { $notas += "Se conservaron archivos existentes: $($omitidos -join ', ')" }
if ($omitidos -contains '.gitignore') { $notas += 'Agrega a tu .gitignore: .env, .env.*, !.env.example, .agente-dev/' }

$estado = [ordered]@{ proyecto = $Nombre; creado = (Get-Date -Format 's'); git = $git; originales = @() }
[IO.File]::WriteAllText((Join-Path $Ruta '.agente-dev\estado.json'), ($estado | ConvertTo-Json), $utf8)
[pscustomobject]@{ proyecto = $Nombre; ruta = $Ruta; git = $git; notas = $notas } | ConvertTo-Json
