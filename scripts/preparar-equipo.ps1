<#
.SYNOPSIS
  Revisa el equipo ANTES de la prueba. Con -Descargar baja las imagenes Docker de las tecnologias indicadas,
  para no gastar en descargas el tiempo de la prueba.
.EXAMPLE
  preparar-equipo.ps1
  preparar-equipo.ps1 -Stack "dotnet,node,postgres" -Descargar
  preparar-equipo.ps1 -Imagenes "eclipse-temurin:21,redis:7" -Descargar
#>
param([string]$Stack, [string]$Imagenes, [switch]$Descargar)
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
. "$PSScriptRoot\lib\Git.ps1"
$catalogo = [ordered]@{
    java = @('maven:3.9-eclipse-temurin-21'); dotnet = @('mcr.microsoft.com/dotnet/sdk:10.0'); node = @('node:24-alpine'); python = @('python:3.14-slim')
    php = @('php:8.4-cli', 'composer:2'); go = @('golang:1.25-alpine'); mysql = @('mysql:8.4'); postgres = @('postgres:18-alpine')
    sqlserver = @('mcr.microsoft.com/mssql/server:2022-latest'); mongo = @('mongo:8.0')
}
$puertos = @{ mysql = 3307; postgres = 5433; sqlserver = 1434; mongo = 27018 }
$pedidos = @($Stack -split '\s*,\s*' | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() })
$malos = @($pedidos | Where-Object { -not $catalogo.Contains($_) })
if ($malos) { Write-Output "No reconozco: $($malos -join ', '). Opciones: $($catalogo.Keys -join ', '). Para otra tecnologia usa -Imagenes."; exit 2 }

$script:bloqueos = 0
function Show-Punto([string]$Estado, [string]$Texto) { Write-Output "[$Estado] $Texto"; if ($Estado -eq 'FALTA') { $script:bloqueos++ } }

$git = Get-Git
if ($git) {
    Show-Punto 'OK' "Git: $git"
    if (-not (& $git config --global user.name) -or -not (& $git config --global user.email)) { Show-Punto 'AVISO' 'Git no tiene user.name/user.email globales; configuralos para poder hacer commits.' }
}
else { Show-Punto 'FALTA' 'Git no esta instalado.' }

$docker = Get-Command docker -ErrorAction SilentlyContinue
$motor = $false
if (-not $docker) { Show-Punto 'FALTA' 'Docker Desktop no esta instalado.' }
else {
    $v = docker version --format '{{.Server.Version}}' 2>$null
    if ($LASTEXITCODE -eq 0 -and $v) { $motor = $true; Show-Punto 'OK' "Docker en marcha ($v)" }
    else { Show-Punto 'FALTA' 'Docker esta instalado pero apagado: abre Docker Desktop.' }
}
$locales = @('java', 'dotnet', 'node', 'python', 'php', 'go' | Where-Object { $c = Get-Command $_ -ErrorAction SilentlyContinue; $c -and $c.Source -notmatch '\\WindowsApps\\' -and ($_ -ne 'dotnet' -or (dotnet --list-sdks 2>$null)) })
Show-Punto 'INFO' "Lenguajes instalados en el equipo: $(if ($locales) { $locales -join ', ' } else { 'ninguno' }). Los demas se usan dentro de Docker."
foreach ($p in @(8080, 5173) + @($pedidos | Where-Object { $puertos[$_] } | ForEach-Object { $puertos[$_] })) {
    if (Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue) { Show-Punto 'AVISO' "Puerto $p ocupado; el plan debe usar otro." } else { Show-Punto 'OK' "Puerto $p libre" }
}
if (-not (Get-Command pdftotext -ErrorAction SilentlyContinue)) { Show-Punto 'INFO' 'No hay lector de PDF; los requisitos en PDF se deben guardar como Word.' }

$lista = @($pedidos | ForEach-Object { $catalogo[$_] }) + @($Imagenes -split '\s*,\s*' | Where-Object { $_ })
if (-not $lista) { Show-Punto 'INFO' "Para revisar o descargar imagenes indica -Stack ($($catalogo.Keys -join ', '))." }
elseif ($motor) {
    foreach ($i in $lista) {
        docker image inspect $i *> $null
        if ($LASTEXITCODE -eq 0) { Show-Punto 'OK' "Imagen $i" }
        elseif ($Descargar) { docker pull $i | Out-Null; if ($LASTEXITCODE -eq 0) { Show-Punto 'OK' "Imagen $i descargada" } else { Show-Punto 'FALTA' "No se pudo descargar $i" } }
        else { Show-Punto 'AVISO' "Falta la imagen $i; ejecuta con -Descargar" }
    }
}
if ($script:bloqueos) { Write-Output "`nResultado: $($script:bloqueos) punto(s) por resolver antes de empezar."; exit 1 }
Write-Output "`nResultado: equipo listo."
exit 0
