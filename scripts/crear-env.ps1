<#
.SYNOPSIS
  Crea .env a partir de .env.example. Cada valor __GENERAR__ se reemplaza por uno aleatorio local.
  Nunca muestra los valores.
#>
param([Parameter(Mandatory)][string]$Carpeta)
$ErrorActionPreference = 'Stop'
$ejemplo = Join-Path $Carpeta '.env.example'
$destino = Join-Path $Carpeta '.env'
if (-not (Test-Path -LiteralPath $ejemplo)) { throw "Falta $ejemplo" }
if (Test-Path -LiteralPath $destino) { Write-Output 'Ya existe .env; no se modifico.'; exit 0 }

$rng = [Security.Cryptography.RandomNumberGenerator]::Create()
$generadas = @(); $vacias = @()
$lineas = foreach ($l in [IO.File]::ReadAllLines((Resolve-Path -LiteralPath $ejemplo).ProviderPath)) {
    if ($l -match '^\s*([A-Za-z_]\w*)=__GENERAR__\s*$') {
        $k = $Matches[1]
        $b = New-Object byte[] $(if ($k -match 'PASS') { 16 } else { 48 })
        $rng.GetBytes($b)
        $generadas += $k
        "$k=" + (($b | ForEach-Object { $_.ToString('x2') }) -join '')
    }
    else { if ($l -match '^\s*([A-Za-z_]\w*)=\s*$') { $vacias += $Matches[1] }; $l }
}
[IO.File]::WriteAllText($destino, (($lineas -join "`n") + "`n"), (New-Object Text.UTF8Encoding($false)))
Write-Output "Creado .env. Generadas: $(if ($generadas) { $generadas -join ', ' } else { 'ninguna' }). Vacias (las completa la persona si hacen falta): $(if ($vacias) { $vacias -join ', ' } else { 'ninguna' })."
