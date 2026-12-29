<#
.SYNOPSIS
  Comprueba que cada linea de los requisitos este citada en docs/scrum/BACKLOG.md (formato REQ-001:11, REQ-001:17-20).
  No depende de la memoria de la IA: compara archivo contra archivo.
#>
param([Parameter(Mandatory)][string]$Proyecto)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
$backlog = Join-Path $Proyecto 'docs\scrum\BACKLOG.md'
if (-not (Test-Path -LiteralPath $backlog)) { throw 'Falta docs/scrum/BACKLOG.md.' }
$citadas = New-Object System.Collections.Generic.HashSet[string]
foreach ($m in [regex]::Matches([IO.File]::ReadAllText($backlog), 'REQ-(\d{3})[\w\-]*(?:\.md)?`?:(\d+(?:-\d+)?(?:,\s?\d+(?:-\d+)?)*)')) {
    foreach ($r in $m.Groups[2].Value -split ',\s?') {
        $e = $r -split '-'; $hasta = [int]$e[-1]
        if ($hasta - [int]$e[0] -gt 60) { continue }   # un rango enorme no demuestra que se leyo cada linea
        for ($i = [int]$e[0]; $i -le $hasta; $i++) { [void]$citadas.Add("$($m.Groups[1].Value):$i") }
    }
}
$rxRequisito = '^\W*(?:RF|RNF|RN|HU|US|CU|REQ|FR|NFR)[\s\-_.]?\d+|\b(?:deb(?:e|en|er[aá]n?)|permit\w+|requier\w+|obligatori\w+|opcional\w*|necesari\w+|m[aá]xim\w+|m[ií]nim\w+|no se puede\w*|entreg\w+|desarroll\w+|constru\w+|implement\w+|must|shall|should|required|optional)\b'
$total = 0; $sin = @(); $otras = @()
foreach ($f in Get-ChildItem -LiteralPath (Join-Path $Proyecto 'docs\requisitos') -Filter 'REQ-*.md' | Sort-Object Name) {
    $num = $f.Name.Substring(4, 3); $ls = [IO.File]::ReadAllLines($f.FullName)
    for ($i = 5; $i -lt $ls.Count; $i++) {
        $t = $ls[$i].Trim()
        if ($t -notmatch '\p{L}{3}' -or $t -match '^#' -or $t -match '^\[IMAGEN\]$') { continue }
        $total++
        if ($citadas.Contains("${num}:$($i + 1)")) { continue }
        $x = [pscustomobject]@{ linea = "REQ-${num}:$($i + 1)"; texto = $(if ($t.Length -gt 160) { $t.Substring(0, 160) + '...' } else { $t }) }
        if ($t -match $rxRequisito) { $sin += $x } else { $otras += $x }
    }
}
[pscustomobject]@{
    lineas_con_contenido = $total; citadas = $total - $sin.Count - $otras.Count
    parecen_requisito_y_faltan = $sin.Count; otras_sin_citar = $otras.Count
    revisar = @($sin | Select-Object -First 60); contexto = @($otras | Select-Object -First 40)
} | ConvertTo-Json -Depth 4
if ($sin.Count) { exit 1 }
exit 0
