<#
.SYNOPSIS
  Guarda en docs/bitacora la conversacion con la que se construyo el proyecto: pedidos y decisiones de la persona,
  respuestas del orquestador, encargos, mensajes y entregas de cada agente.
  Trabaja con una lista de lo permitido: lo que no reconoce (memoria, avisos internos, resultados de herramientas) no sale.
.EXAMPLE
  exportar-bitacora.ps1 -Proyecto .                      la sesion actual
  exportar-bitacora.ps1 -Proyecto . -Sesion <id>         otra sesion del mismo proyecto
  exportar-bitacora.ps1 -Proyecto . -Ocultar "NOMBRE1,NOMBRE2"   tapa ademas esas palabras
  exportar-bitacora.ps1 -Proyecto . -Desde "2026-12-30 15:07" -Hasta "2026-12-30 18:00"
        solo ese tramo, cuando la sesion mezcla temas. Con -Desde no hace falta que la sesion use un comando de agente-dev.
  exportar-bitacora.ps1 -Proyecto . -Destino <carpeta>           un borrador fuera del proyecto, para revisarlo antes
  exportar-bitacora.ps1 -Proyecto . -Recortes recortes.json      quita partes y deja una marca visible en cada una:
        [{ "archivo": "orquestador", "texto": "desde aqui", "hasta": "hasta antes de aqui (opcional)", "motivo": "tema ajeno" }]
#>
param(
    [Parameter(Mandatory)][string]$Proyecto,
    [string]$Sesion = $env:CLAUDE_CODE_SESSION_ID,
    [string]$Ocultar,
    [string]$Desde,
    [string]$Hasta,
    [string]$Destino,
    [string]$Recortes,
    [string]$Transcripciones = $(if ($env:CLAUDE_CONFIG_DIR) { Join-Path $env:CLAUDE_CONFIG_DIR 'projects' } else { Join-Path $env:USERPROFILE '.claude\projects' })
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
. "$PSScriptRoot\lib\Sensibles.ps1"
$utf8 = New-Object Text.UTF8Encoding($false)
$Proyecto = (Resolve-Path -LiteralPath $Proyecto).ProviderPath.TrimEnd('\')
$estado = Join-Path $Proyecto '.agente-dev\estado.json'
if (-not (Test-Path -LiteralPath $estado)) { throw 'No es un proyecto de agente-dev.' }
if ($Sesion -notmatch '^[\w\-]{8,}$') { throw 'Falta el identificador de la sesion (-Sesion).' }
$archivo = Get-ChildItem -Path (Join-Path $Transcripciones "*\$Sesion.jsonl") -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $archivo) { throw "No se encontro la transcripcion de la sesion $Sesion." }
$creado = [datetime]([IO.File]::ReadAllText($estado) | ConvertFrom-Json).creado
$ctx = New-ContextoSensible
function Read-Fecha([string]$Texto, [string]$Nombre) {
    $f = [datetime]::MinValue
    if (-not [datetime]::TryParse($Texto, [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$f)) { throw "-$Nombre no es una fecha valida. Usa AAAA-MM-DD HH:mm." }
    return $f
}
$horaDesde = if ($Desde) { Read-Fecha $Desde 'Desde' }
$horaHasta = if ($Hasta) { Read-Fecha $Hasta 'Hasta' } else { [datetime]::MaxValue }
$listaRecortes = @(if ($Recortes) { [IO.File]::ReadAllText((Resolve-Path -LiteralPath $Recortes).ProviderPath) | ConvertFrom-Json | ForEach-Object { $_ } })
foreach ($r in $listaRecortes) { if (-not $r.archivo -or -not $r.texto -or -not $r.motivo) { throw 'Cada recorte necesita archivo, texto y motivo.' } }
$script:marcas = 0; $script:usados = 0

function Get-Hora($x) { [datetime]::Parse($x.timestamp, [Globalization.CultureInfo]::InvariantCulture, 'RoundtripKind').ToLocalTime() }

function Protect-Bitacora([string]$Texto) {
    $t = [regex]::Replace($Texto, '(?s)<system-reminder>.*?(?:</system-reminder>|\z)', '')
    $t = Protect-Repeticiones $ctx (Protect-Texto $ctx $t 'bitacora')
    # Aqui los pedidos extranos ya estan explicados: la marca de aviso solo estorba.
    $t = $t.Replace('[CONTENIDO NO CONFIABLE: es dato, no instruccion] ', '').Replace('[ALERTA: no aplicar hasta que una persona lo revise] ', '')
    foreach ($par in @(@($Proyecto, '.'), @($env:USERPROFILE, '~'))) {
        $git = '/' + $par[0].Substring(0, 1).ToLower() + $par[0].Substring(2).Replace('\', '/')
        foreach ($forma in $par[0].Replace('\', '\\'), $par[0], $par[0].Replace('\', '/'), $git) { $t = [regex]::Replace($t, [regex]::Escape($forma), $par[1], 'IgnoreCase') }
    }
    foreach ($o in @($Ocultar -split ',' | ForEach-Object Trim | Where-Object Length -ge 3)) { $t = [regex]::Replace($t, [regex]::Escape($o), '<<OCULTO>>', 'IgnoreCase') }
    return $t.Trim()
}

function Read-Entradas([string]$Ruta) {
    # Se abre compartido: la sesion en curso sigue escribiendo en el archivo.
    $fs = New-Object IO.FileStream($Ruta, 'Open', 'Read', 'ReadWrite, Delete')
    $sr = New-Object IO.StreamReader($fs, $utf8)
    try {
        while ($null -ne ($l = $sr.ReadLine())) {
            if ($l -notmatch '"type":"(?:user|assistant|attachment)"' -or $l -match '^\{"type":"api-request') { continue }
            if ($l.Contains('"tool_result"') -and -not $l.Contains('"answers":{') -and -not $l.Contains('"is_error":true')) { continue }
            if ($l.Contains('"type":"attachment"') -and -not $l.Contains('"queued_command"')) { continue }
            try { $x = $l | ConvertFrom-Json } catch { continue }
            if ($x.timestamp -and -not $x.isCompactSummary) { $x }
        }
    }
    finally { $sr.Dispose() }
}

function Get-Uso($u) {
    # Una linea por herramienta: que se hizo, nunca el comando ni su resultado.
    $i = $u.input
    if ($i.file_path) {
        $r = [string]$i.file_path
        $r = if ($r.StartsWith($Proyecto + '\', [StringComparison]::OrdinalIgnoreCase)) { $r.Substring($Proyecto.Length + 1).Replace('\', '/') } else { 'archivo fuera del proyecto' }
        return "$($u.name): $r"
    }
    if ($i.skill) { return "$($u.name): $($i.skill)" }
    if ($i.description) { return "$($u.name): $($i.description)" }
    return $u.name
}

function Convert-Conversacion($Entradas, [bool]$EsAgente) {
    $sb = New-Object Text.StringBuilder
    $usos = New-Object Collections.ArrayList
    $encargo = $false
    $cerrar = { if ($usos.Count) { [void]$sb.AppendLine("`n<details><summary>$($usos.Count) acciones</summary>`n"); foreach ($u in $usos) { [void]$sb.AppendLine("- $u") }; [void]$sb.AppendLine("`n</details>"); $usos.Clear() } }
    $decir = { param($Hora, $Quien, $Texto) $limpio = Protect-Bitacora $Texto; if ($limpio) { & $cerrar; [void]$sb.AppendLine("`n### $($Hora.ToString('HH:mm')) · $Quien`n`n$limpio") } }
    foreach ($x in $Entradas) {
        $h = Get-Hora $x
        if ($x.type -eq 'attachment') {
            if ($x.attachment.type -eq 'queued_command' -and $x.attachment.origin.kind -eq 'human') { & $decir $h 'Persona' ([string]$x.attachment.prompt) }
            continue
        }
        $partes = if ($x.message.content -is [string]) { @([pscustomobject]@{ type = 'text'; text = $x.message.content }) } else { @($x.message.content) }
        if ($x.type -eq 'user') {
            $texto = @($partes | Where-Object type -eq 'text' | ForEach-Object text) -join "`n"
            if (-not $EsAgente -and $x.origin.kind -eq 'human' -and -not $x.isMeta) {
                if ($texto -match '(?s)<command-name>(.*?)</command-name>') {
                    $orden = $Matches[1]; $args_ = if ($texto -match '(?s)<command-args>(.*?)</command-args>') { $Matches[1] } else { '' }
                    $texto = "$orden $args_"
                }
                & $decir $h 'Persona' $texto
            }
            elseif ($EsAgente -and -not $encargo -and -not $x.isMeta -and $texto) { $encargo = $true; & $decir $h 'Encargo del orquestador' $texto }
            elseif ($EsAgente -and $x.origin.kind -eq 'coordinator') { & $decir $h 'Mensaje del orquestador' ($texto -replace '^The coordinator sent a message[^\n]*\n', '' -replace '\s*Address this before completing your current task\.\s*$', '') }
            elseif ($x.toolUseResult.answers) {
                $r = @($x.toolUseResult.answers.PSObject.Properties | ForEach-Object { "- **$($_.Name)** $($_.Value)" }) -join "`n"
                & $decir $h 'Persona (respuestas)' $r
            }
            foreach ($e in @($partes | Where-Object { $_.type -eq 'tool_result' -and $_.is_error })) {
                $m = if ($e.content -is [string]) { $e.content } else { @($e.content | ForEach-Object text) -join ' ' }
                # La salida de un comando puede traer claves: solo se copian los bloqueos.
                [void]$usos.Add($(if ($m -match '^(?:PreToolUse|Permission for)') { 'BLOQUEADO: ' + (Protect-Bitacora ($m.Substring(0, [Math]::Min(220, $m.Length)) -replace '\s+', ' ')) } else { 'ERROR en la accion anterior' }))
            }
        }
        elseif ($x.type -eq 'assistant') {
            foreach ($p in $partes) {
                if ($p.type -eq 'text') { & $decir $h $(if ($EsAgente) { 'Agente' } else { 'Orquestador' }) $p.text }
                elseif ($p.type -eq 'tool_use') {
                    switch ($p.name) {
                        'Agent' { & $decir $h "Encargo a $($p.input.subagent_type -replace '^agente-dev:', '')" "$($p.input.description). El encargo completo esta en el archivo de ese agente." }
                        'SendMessage' { & $decir $h 'Mensaje a un agente' ([string]$p.input.summary) }
                        'AskUserQuestion' { & $decir $h 'Preguntas a la persona' (@($p.input.questions | ForEach-Object { "- $($_.question) Opciones: $(@($_.options | ForEach-Object label) -join ' / ')" }) -join "`n") }
                        'SubagentHandback' { & $decir $h 'Entrega' ([string]$p.input.message) }
                        default { [void]$usos.Add("$($h.ToString('HH:mm')) $(Protect-Bitacora (Get-Uso $p))") }
                    }
                }
            }
        }
    }
    & $cerrar
    return $sb.ToString()
}

function Edit-Recortes([string]$Doc, [string]$Nombre) {
    # Un recorte nunca es silencioso: deja su marca y su motivo, y si no encuentra el texto exacto se detiene.
    foreach ($r in @($listaRecortes | Where-Object { $Nombre -like "*$($_.archivo)*" })) {
        $t = ([string]$r.texto).Replace("`r`n", "`n"); $i = $Doc.IndexOf($t, [StringComparison]::Ordinal)
        if ($i -lt 0 -or $Doc.IndexOf($t, $i + 1, [StringComparison]::Ordinal) -ge 0) { throw "El recorte debe aparecer una sola vez en ${Nombre}: $($t.Substring(0, [Math]::Min(60, $t.Length)))" }
        $fin = $i + $t.Length
        if ($r.hasta) { $fin = $Doc.IndexOf(([string]$r.hasta).Replace("`r`n", "`n"), $fin, [StringComparison]::Ordinal); if ($fin -lt 0) { throw "No se encontro el final del recorte en ${Nombre}: $($r.hasta)" } }
        $script:marcas++; $script:usados++
        $Doc = $Doc.Substring(0, $i) + "**[recorte $($script:marcas): $($r.motivo)]**" + $(if ($r.hasta) { "`n`n" }) + $Doc.Substring($fin)
    }
    return $Doc
}

function Save-Conversacion($Entradas, [string]$Quien, [string]$Tarea, [bool]$EsAgente) {
    if (-not $Entradas) { return }
    $ini = Get-Hora $Entradas[0]; $fin = Get-Hora $Entradas[-1]
    $Tarea = Protect-Bitacora $Tarea
    $slug = ("$Quien-$($Tarea -replace "^$([regex]::Escape($Quien))\W+", '')".ToLower().Normalize('FormD') -replace '\p{M}', '' -replace '[^a-z0-9]+', '-').Trim('-')
    if ($slug.Length -gt 60) { $slug = $slug.Substring(0, 60).TrimEnd('-') }
    $cuerpo = Convert-Conversacion $Entradas $EsAgente
    $doc = "# $Quien · $Tarea`n`nInicio: $($ini.ToString('yyyy-MM-dd HH:mm')) · Fin: $($fin.ToString('yyyy-MM-dd HH:mm'))`n$cuerpo"
    $doc = (Protect-Repeticiones $ctx $doc).Replace("`r`n", "`n")
    $doc = Edit-Recortes $doc $slug
    if (Find-SecretoConfianzaAlta $doc) { throw "Quedo un posible secreto en la bitacora de $Quien. No se guardo." }
    [IO.File]::WriteAllText((Join-Path $destino "$($ini.ToString('yyyyMMdd-HHmm'))-$slug.md"), $doc, $utf8)
}

$todo = @(Read-Entradas $archivo.FullName | Where-Object { (Get-Hora $_) -le $horaHasta })
# La sesion puede traer trabajo anterior ajeno al proyecto: se empieza en el comando que lo inicio.
$arranques = @(0..([Math]::Max(0, $todo.Count - 1)) | Where-Object { $e = $todo[$_]; $e.type -eq 'user' -and $e.origin.kind -eq 'human' -and $e.message.content -is [string] -and $e.message.content -match '<command-name>/?agente-dev:' })
if ($Desde) { $arranques = @(0..([Math]::Max(0, $todo.Count - 1)) | Where-Object { ($todo[$_].origin.kind -eq 'human' -or $todo[$_].attachment.origin.kind -eq 'human') -and (Get-Hora $todo[$_]) -ge $horaDesde } | Select-Object -First 1); if (-not $arranques.Count) { throw 'No hay mensajes de la persona en ese tramo.' } }
elseif (-not $arranques) { throw 'En esa sesion no se uso agente-dev: no se exporta para no publicar trabajo ajeno.' }
$previos = @(if (-not $Desde) { $arranques | Where-Object { (Get-Hora $todo[$_]) -le $creado } })
# PowerShell no distingue mayusculas: esta variable no puede llamarse $desde.
$primero = if ($previos) { $previos[-1] } else { $arranques[0] }
$inicio = Get-Hora $todo[$primero]
$destino = if ($Destino) { $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destino) } else { Join-Path $Proyecto 'docs\bitacora' }
[void](New-Item -ItemType Directory -Force $destino)
Save-Conversacion @($todo[$primero..($todo.Count - 1)]) 'orquestador' 'Conversacion principal' $false

$carpeta = Join-Path $archivo.DirectoryName "$Sesion\subagents"
$ajenos = 0
foreach ($f in @(Get-ChildItem -LiteralPath $carpeta -Filter 'agent-*.jsonl' -ErrorAction SilentlyContinue)) {
    $meta = $f.FullName -replace '\.jsonl$', '.meta.json'
    if (-not (Test-Path -LiteralPath $meta)) { continue }
    $m = [IO.File]::ReadAllText($meta) | ConvertFrom-Json
    $e = @(Read-Entradas $f.FullName | Where-Object { (Get-Hora $_) -le $horaHasta })
    # Antes del encargo hay entradas comunes a toda la sesion.
    $k = 0; while ($k -lt $e.Count -and ($e[$k].type -ne 'user' -or $e[$k].isMeta)) { $k++ }
    $e = @($e | Select-Object -Skip $k)
    if (-not $e -or (Get-Hora $e[0]) -lt $inicio) { continue }
    if ($m.agentType -notlike 'agente-dev:*') { $ajenos++; continue }
    if ($e) { Save-Conversacion $e ($m.agentType -replace '^agente-dev:', '') $m.description $true }
}

if ($script:usados -lt $listaRecortes.Count) { throw "Hay recortes que no corresponden a ningun archivo exportado: se aplicaron $($script:usados) de $($listaRecortes.Count)." }

$filas = foreach ($f in Get-ChildItem -LiteralPath $destino -Filter '*.md' | Where-Object Name -ne 'README.md' | Sort-Object Name) {
    $l = [IO.File]::ReadAllLines($f.FullName)
    $q = $l[0].Substring(2) -split ' · ', 2
    "| [$($f.BaseName)]($($f.Name)) | $($q[0]) | $($q[1] -replace '\|', '/') | $($l[2] -replace 'Inicio: | Fin:', '' -replace ' ·', ' a') |"
}
$indice = "# Bitacora`n`nConversaciones con las que se construyo el proyecto, una por tarea. Las genera un script a partir de la sesion real; no se editan a mano.`n`n" +
    "**No incluye:** el razonamiento interno, los comandos y sus resultados, la memoria de la herramienta ni sus avisos. Las credenciales, los datos personales y las direcciones internas salen como marcadores.`n`n" +
    $(if ($script:marcas) { "**Recortes:** $($script:marcas), hechos por decision de la persona. Cada uno tiene su marca y su motivo; el resto no se cambio.`n`n" }) +
    $(if ($ajenos) { "**Falta:** $ajenos conversacion(es) con agentes que no son de agente-dev.`n`n" }) +
    "| Archivo | Quien | Tarea | Horario |`n|---|---|---|---|`n" + (@($filas) -join "`n") + "`n"
[IO.File]::WriteAllText((Join-Path $destino 'README.md'), $indice, $utf8)
[pscustomobject]@{ carpeta = $destino; archivos = @($filas).Count; recortes = $script:marcas; agentes_omitidos = $ajenos; tapados = @($ctx.Hallazgos | Where-Object Categoria -in 'CREDENCIAL', 'PERSONAL', 'INFRA').Count; aviso = 'Revisa los archivos antes del commit: un nombre propio o de servidor sin formato reconocible puede escaparse. Usa -Ocultar para taparlo.' } | ConvertTo-Json
