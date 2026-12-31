<#
.SYNOPSIS
  Revisa lo que se puede comprobar de una entrega antes de cerrarla: reglas del proyecto, pipeline, analisis de codigo,
  bitacora, wiki, historial de Git y version. No corrige nada. Sale con 1 si falta algo.
.EXAMPLE
  revisar-entrega.ps1 -Proyecto .
  revisar-entrega.ps1 -Proyecto . -SinVersion      antes de integrar a main
#>
param([Parameter(Mandatory)][string]$Proyecto, [switch]$SinVersion)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
. "$PSScriptRoot\lib\Git.ps1"
$Proyecto = (Resolve-Path -LiteralPath $Proyecto).ProviderPath
$puntos = New-Object Collections.ArrayList
function Add-Punto([string]$Que, [bool]$Cumple, [string]$Falta) { [void]$puntos.Add([pscustomobject]@{ punto = $Que; cumple = $Cumple; falta = $(if ($Cumple) { '' } else { $Falta }) }) }
function Read-Texto([string]$Rel) { $f = Join-Path $Proyecto $Rel; if (Test-Path -LiteralPath $f -PathType Leaf) { [IO.File]::ReadAllText($f) } else { '' } }

$sinCompletar = @(Get-ChildItem -Path (Join-Path $Proyecto '*.md'), (Join-Path $Proyecto 'docs\*.md'), (Join-Path $Proyecto 'docs\wiki\*.md') -ErrorAction SilentlyContinue |
    Where-Object { [IO.File]::ReadAllText($_.FullName).Contains('<!-- COMPLETAR') } | ForEach-Object Name)
Add-Punto 'Documentos completos' (-not $sinCompletar) "Tienen partes de la plantilla sin completar: $($sinCompletar -join ', ')."
$agentes = Read-Texto 'AGENTS.md'
Add-Punto 'AGENTS.md con comandos y reglas propias' ($agentes -match '(?m)^## Comandos\s+\S' -and $agentes -match '(?m)^## Reglas propias[^\n]*\s+\S' -and $agentes -notmatch '<!-- COMPLETAR') 'Agrega los comandos probados y las reglas de este proyecto.'

$yml = @(Get-ChildItem -Path (Join-Path $Proyecto '.gitlab-ci.yml'), (Join-Path $Proyecto '.github\workflows\*.yml'), (Join-Path $Proyecto '.github\workflows\*.yaml') -ErrorAction SilentlyContinue)
$ci = (@($yml | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n") -replace '(?m)^\s*#.*$', ''
Add-Punto 'Pipeline' ($yml.Count -gt 0) 'Crea .gitlab-ci.yml o .github/workflows/ (referencias/pipeline.md).'
if ($yml) {
    Add-Punto 'El pipeline bloquea' ($ci -notmatch 'allow_failure:\s*true|continue-on-error:\s*true') 'Hay pasos que pueden fallar sin detenerlo.'
    Add-Punto 'El pipeline revisa secretos y documentos' ($ci -match 'revisar-secretos' -and $ci -match 'revisar-docs') 'Agrega scripts/revisar-secretos.sh y scripts/revisar-docs.sh.'
    Add-Punto 'El pipeline revisa el historial' ($ci -match 'revisar-secretos\.sh\s+--historial' -and $ci -match 'GIT_DEPTH:\s*["'']?0|fetch-depth:\s*0') 'Usa revisar-secretos.sh --historial y descarga todo el historial (GIT_DEPTH: "0" o fetch-depth: 0).'
    Add-Punto 'El pipeline analiza el codigo' ($ci -match '(?i)lint|ruff|checkstyle|spotbugs|spotless|pint|phpstan|golangci|dotnet format') 'Agrega el analisis estatico de backend y frontend.'
    foreach ($parte in 'backend', 'frontend') { if (Test-Path -LiteralPath (Join-Path $Proyecto $parte)) { Add-Punto "El pipeline cubre $parte" ($ci -match $parte) "Falta $parte en el pipeline." } }
}
Add-Punto 'Verificacion rapida del commit' (Test-Path -LiteralPath (Join-Path $Proyecto 'scripts\verificar.sh')) 'Falta scripts/verificar.sh.'

# Con nombre de imagen fijo, "docker compose up" reutiliza una version anterior si ya esta en el equipo.
$viejas = @(Get-ChildItem -Path (Join-Path $Proyecto 'compose*.y*ml'), (Join-Path $Proyecto 'docker-compose*.y*ml') -ErrorAction SilentlyContinue | Where-Object {
        $c = [IO.File]::ReadAllText($_.FullName) -replace '(?m)^\s*#.*$', ''
        @([regex]::Split($c, '(?m)^  (?=[\w\-]+:\s*$)') | Where-Object { $_ -match '(?m)^    build:' -and $_ -match '(?m)^    image:' -and $_ -notmatch '(?m)^    pull_policy:\s*build' }).Count
    } | ForEach-Object Name)
Add-Punto 'Docker arranca la version de la carpeta' (-not $viejas) "Un servicio con build e image necesita pull_policy: build en $($viejas -join ', ')."

$bit = @(Get-ChildItem -Path (Join-Path $Proyecto 'docs\bitacora\*.md') -ErrorAction SilentlyContinue | Where-Object Name -ne 'README.md')
Add-Punto 'Bitacora' ($bit.Count -gt 0) 'Ejecuta exportar-bitacora.ps1.'

$reglas = @([regex]::Matches((Read-Texto 'docs\scrum\BACKLOG.md'), '(?m)^\|\s*(RN-\d+)\s*\|') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$paginas = @(Get-ChildItem -Path (Join-Path $Proyecto 'docs\wiki\reglas\*.md') -ErrorAction SilentlyContinue)
$sinPagina = @($reglas | Where-Object { $r = $_; -not ($paginas | Where-Object Name -match "^$r\b") })
Add-Punto 'Una pagina por regla de negocio' (-not $sinPagina) "Sin pagina en docs/wiki/reglas: $($sinPagina -join ', ')."
$aisladas = @($paginas | Where-Object { [IO.File]::ReadAllText($_.FullName) -notmatch '\]\([^)]+\)' } | ForEach-Object Name)
Add-Punto 'Reglas enlazadas a su fuente' (-not $aisladas) "Sin enlaces: $($aisladas -join ', ')."

$git = Get-Git
if ($git -and (Test-Path -LiteralPath (Join-Path $Proyecto '.git'))) {
    # Los archivos generados y las imagenes no hacen grande un commit.
    $grandes = @(); $actual = $null; $n = 0; $nuevos = 0
    $cerrar = { if ($actual -and $n -gt 40) { $script:grandes += "$actual ($n archivos)" } }
    foreach ($l in @(& $git -C $Proyecto -c core.quotepath=off log --no-merges --name-only --format='@@%h %s') + '@@fin') {
        if ($l.StartsWith('@@')) { . $cerrar; $actual = $l.Substring(2); $n = 0 }
        elseif ($l -and $l -notmatch '(?:lock(?:\.json|\.yaml)?|\.sum|\.png|\.jpg|\.svg|\.webp)$|^docs/(?:bitacora|requisitos)/') { $n++ }
    }
    $mezcla = @(& $git -C $Proyecto log --no-merges --format='%h %s' | Where-Object { @([regex]::Matches($_, 'HU-\d{3}') | ForEach-Object Value | Select-Object -Unique).Count -gt 2 -or $_ -match 'HU-\d{3}\s*(?:\.\.|a)\s*HU-\d{3}' })
    Add-Punto 'Commits pequenos' (-not $grandes) "Con mas de 40 archivos: $($grandes -join '; '). No reescribas el historial: divide los siguientes."
    Add-Punto 'Un commit por historia' (-not $mezcla) "Juntan muchas historias: $($mezcla -join '; ')."
    $merges = @(& $git -C $Proyecto log --all --merges --format='%s')
    Add-Punto 'Ramas por historia integradas' (@($merges | Where-Object { $_ -match 'feature/|HU-\d{3}' }).Count -gt 0) 'No hay integraciones de ramas feature/HU-NNN en develop.'
    if (-not $SinVersion) {
        $tag = @(& $git -C $Proyecto tag --merged main 2>$null | Where-Object { $_ -match '^v\d+\.\d+\.\d+' })
        Add-Punto 'Version etiquetada en main' ($tag.Count -gt 0) 'Falta la etiqueta (git tag -a v1.0.0).'
    }
}
$mal = @($puntos | Where-Object { -not $_.cumple })
[pscustomobject]@{ resultado = $(if ($mal) { 'FALTA' } else { 'COMPLETA' }); cumple = "$($puntos.Count - $mal.Count) de $($puntos.Count)"; faltan = @($mal | Select-Object punto, falta) } | ConvertTo-Json -Depth 4
if ($mal) { exit 1 }
exit 0
