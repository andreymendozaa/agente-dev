# Hook PreToolUse. Solo actua dentro de proyectos creados por agente-dev (carpeta .agente-dev).
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)

function Send-Decision([string]$Decision, [string]$Motivo) {
    @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; permissionDecision = $Decision; permissionDecisionReason = "[agente-dev] $Motivo" } } | ConvertTo-Json -Compress -Depth 4
    exit 0
}

function Find-Raiz([string]$Desde) {
    if (-not $Desde) { return $null }
    $d = $Desde
    while ($d) {
        if (Test-Path -LiteralPath (Join-Path $d '.agente-dev') -PathType Container) { return $d }
        $p = [IO.Path]::GetDirectoryName($d)
        if ($p -eq $d) { break }
        $d = $p
    }
    return $null
}

$raiz = $null
try {
    $lector = New-Object IO.StreamReader([Console]::OpenStandardInput(), (New-Object Text.UTF8Encoding($false)))
    $ev = $lector.ReadToEnd() | ConvertFrom-Json
    $in = $ev.tool_input
    $ruta = @($in.file_path, $in.notebook_path, $in.path | Where-Object { $_ })[0]
    if ($ruta) {
        $ruta = $ruta.Replace('/', '\')
        if (-not [IO.Path]::IsPathRooted($ruta)) { $ruta = Join-Path $ev.cwd $ruta }
        $ruta = [IO.Path]::GetFullPath($ruta)
    }
    $raiz = Find-Raiz $ruta
    if (-not $raiz) { $raiz = Find-Raiz $ev.cwd }
    $cmd = [string]$in.command
    if (-not $raiz -and $cmd) {
        # Comandos lanzados desde fuera que nombran una ruta del proyecto.
        foreach ($m in [regex]::Matches($cmd, '[A-Za-z]:[\\/][^"''|;<>]*')) { $raiz = Find-Raiz ($m.Value.Trim().Replace('/', '\')); if ($raiz) { break } }
    }
    if (-not $raiz) { exit 0 }

    . "$PSScriptRoot\lib\Sensibles.ps1"
    $rxEnv = '(?:^|[\\/\s"''=:])\.env(?!\.(?:example|sample|template)\b)(?:\.[\w\-]+)?(?=$|[\s"'';|&)<>])'
    $originales = @()
    $fe = Join-Path $raiz '.agente-dev\estado.json'
    if (Test-Path -LiteralPath $fe) { $originales = @(([IO.File]::ReadAllText($fe) | ConvertFrom-Json).originales | Where-Object { $_ }) }

    if ($ruta) {
        if ($ruta -match $rxEnv) { Send-Decision 'deny' 'Los archivos .env no se leen ni se escriben desde la IA. Para crearlo usa scripts/crear-env.ps1; para documentar variables edita .env.example.' }
        foreach ($o in $originales) {
            if ($ruta -eq $o -or $ruta.StartsWith($o + '\', [StringComparison]::OrdinalIgnoreCase)) { Send-Decision 'deny' 'Es el requisito original sin sanear. Lee la copia segura en docs/requisitos/.' }
        }
        if ($ruta.StartsWith((Join-Path $raiz '.agente-dev\cuarentena'), [StringComparison]::OrdinalIgnoreCase)) { Send-Decision 'ask' 'Imagen en cuarentena: autoriza solo si ya la miraste y no muestra claves ni datos personales.' }
        if ($ev.tool_name -match '^(?:Write|Edit|NotebookEdit)$') {
            $rel = if ($ruta.StartsWith($raiz + '\', [StringComparison]::OrdinalIgnoreCase)) { $ruta.Substring($raiz.Length + 1) } else { '' }
            if ($rel -match '^\.agente-dev\\|^docs\\requisitos\\') { Send-Decision 'deny' 'El estado, las alertas y la copia de los requisitos los administran los scripts del plugin.' }
            if ($rel -and $rel -notmatch '^(?:docs|contrato)\\') {
                . "$PSScriptRoot\lib\Alertas.ps1"
                $bloq = @(Get-AlertasBloqueantes $raiz)
                if ($bloq) { Send-Decision 'deny' "No se escribe codigo con alertas bloqueantes sin decision: $($bloq.id -join ', '). Presentalas a la persona (docs/requisitos/ALERTAS.md)." }
            }
        }
    }
    if ($in.glob -and $in.glob -match $rxEnv) { Send-Decision 'deny' 'No se buscan contenidos dentro de archivos .env.' }

    $nuevo = @($in.content, $in.new_string, $in.new_source | Where-Object { $_ }) -join "`n"
    $tipo = Find-SecretoConfianzaAlta $nuevo
    if ($tipo) { Send-Decision 'deny' "El contenido incluye un secreto ($tipo). Usa una variable de entorno y documentala en .env.example sin valor." }

    if ($cmd) {
        # Lo que se busca es la accion, no la mencion: se apartan el texto de un archivo que se esta escribiendo
        # (cat > README.md <<'EOF' ... EOF), los desvios que no escriben (2>/dev/null) y el patron de grep.
        # Lo que se entrega a un interprete (bash, node, python <<EOF) o se guarda como script si se revisa completo.
        $accion = [regex]::Replace($cmd, '(?ms)^(?![^\r\n]*\.(?:sh|bash|ps1|psm1|cmd|bat|[cm]?js|[cm]?ts|py|rb|pl|php)\b)(?<ini>[^\r\n]*\b(?:cat|tee)\b[^\r\n|]*<<-?\s*(["'']?)(?<fin>\w+)\1[^\r\n|]*)\r?\n.*?^\s*\k<fin>[ \t]*\r?$', '${ini}')
        $accion = $accion -replace '\d?>{1,2}\s*(?:/dev/null|\$null\b|&\d)', ' '
        $accion = [regex]::Replace($accion, '(?<![\w\-])(?:grep|egrep|rg)(?:\s+(?:-(?![a-zA-Z]*[fg])[a-zA-Z]+|--(?!include|exclude|file|glob|iglob)[\w\-]+))*\s+(?:"[^"]*"|''[^'']*''|[^\s"''|;&<>]+)', 'grep PATRON')
        if ($cmd -match 'alertas\.ps1\b.*\bresolver\b') { Send-Decision 'ask' 'Vas a dar por resuelta una alerta de los requisitos. Confirma solo si la decision es tuya.' }
        if ($accion -match 'alertas\.json|ALERTAS\.md' -and $accion -match '(?:>|Set-Content|Out-File|Add-Content|WriteAllText|Remove-Item|\brm\b|\bdel\b|\bsed\s+-i|\btee\b)') { Send-Decision 'deny' 'Las alertas solo se cambian con alertas.ps1.' }
        $tipo = Find-SecretoConfianzaAlta $cmd
        if ($tipo) { Send-Decision 'deny' "El comando incluye un secreto ($tipo)." }
        $git = '\bgit(?:\.exe)?["'']?(?:\s+-{1,2}[\w\-.=]+(?:\s+(?:"[^"]*"|''[^'']*''|[^\s\-]\S*))?)*?\s+'
        if ($cmd -match '--no-verify\b' -or $cmd -match ($git + 'commit\b[^;|&\r\n]*\s-[a-zA-Z]*n[a-zA-Z]*\b(?=[^"'']*(?:["''][^"'']*["''][^"'']*)*$)')) { Send-Decision 'deny' 'No se saltan los hooks de Git. Corrige la causa del fallo.' }
        if ($cmd -match ($git + 'push\b[^;|&\r\n]*(?:\s--force\S*|\s-f\b|\s\+\S)')) { Send-Decision 'deny' 'No se reescribe el historial remoto.' }
        if ($cmd -match ($git + 'push\b')) { Send-Decision 'ask' 'Publicar en el remoto requiere tu confirmacion.' }
        if ($cmd -match ($git + '(?:reset\s+--hard|clean\s+-\w*f)')) { Send-Decision 'ask' 'Este comando descarta trabajo sin guardar.' }
        if ($cmd -match '(?:curl|wget|iwr|irm|Invoke-WebRequest|Invoke-RestMethod)\b[^|\r\n]*\|\s*(?:sudo\s+)?(?:sh|bash|iex|Invoke-Expression)\b') { Send-Decision 'deny' 'No se ejecutan scripts descargados sin revisarlos.' }
        if ($cmd -match '\bdocker(?:\.exe)?["'']?[\s-]+compose\b[^;|&\r\n]*\sconfig\b(?![^;|&\r\n]*(?:\s-q\b|--quiet|--services|--images|--volumes|--no-interpolate))') { Send-Decision 'deny' '"docker compose config" imprime los secretos. Usa --quiet para validar.' }
        if ($cmd -match '\bdocker\b[^;|&\r\n]*(?:\sdown\b[^;|&\r\n]*(?:\s-v\b|--volumes)|\svolume\s+(?:rm|prune)|\ssystem\s+prune)') { Send-Decision 'ask' 'Este comando borra volumenes o datos de Docker.' }
        if ($cmd -match '(?:^|[;|&"''\s])(?:printenv|(?:Get-ChildItem|gci|ls|dir)\s+env:)' -or $cmd -match '^\s*env\s*(?:$|\|)') { Send-Decision 'deny' 'Listar todas las variables de entorno puede mostrar secretos.' }
        if ($accion -match $rxEnv -and $accion -match '(?<![\w\-])(?:cat|type|gc|Get-Content|more|less|head|tail|sed|awk|grep|rg|Select-String|sls|findstr|strings|ReadAllText|ReadAllLines|cp|copy|Copy-Item|mv|Move-Item|git(?:\.exe)?["'']?\s+add)(?![\w\-])') { Send-Decision 'deny' 'Los archivos .env no se leen, copian ni versionan desde la IA. Usa scripts/crear-env.ps1.' }
        if ($cmd -notmatch 'extraer-requisitos\.ps1') {
            foreach ($o in $originales) {
                if ($cmd.Replace('/', '\').IndexOf($o, [StringComparison]::OrdinalIgnoreCase) -ge 0) { Send-Decision 'deny' 'El comando toca el requisito original sin sanear. Usa la copia de docs/requisitos/.' }
            }
        }
    }
    exit 0
}
catch {
    # Si la revision falla dentro de un proyecto protegido, decide la persona.
    if ($raiz) { Send-Decision 'ask' 'La revision de seguridad fallo; confirma manualmente esta accion.' }
    exit 0
}
