# Lectores de documentos sin dependencias (solo .NET). Todo se lee en memoria:
# ningun nombre de archivo que venga dentro de un comprimido se usa para escribir en disco.

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$script:MaxBytesEntrada = 50MB
$script:MaxBytesTotal   = 300MB
$script:MaxEntradas     = 3000
$script:MaxProfundidad  = 3
$script:BytesLeidos     = 0
$script:RxTexto   = '\.(?:txt|md|markdown|csv|tsv|json|ya?ml|xml|html?|sql|ini|cfg|conf|properties|env|java|ts|tsx|js|jsx|cs|py|php|css|scss|sh|ps1|puml|mmd|http|gradle|toml)$'
$script:RxImagen  = '\.(?:png|jpe?g|gif|bmp|webp|svg|emf|wmf|tiff?)$'
$script:RxOmitir  = '(?:^|/)(?:node_modules|\.git|target|dist|build|bin|obj|\.venv|__pycache__|__MACOSX)/|(?:^|/)(?:\.DS_Store|Thumbs\.db|~\$[^/]*)$'

function New-Documento([string]$Ruta, [string]$Tipo) {
    [pscustomobject]@{ Ruta = $Ruta; Tipo = $Tipo; Texto = ''; Leido = $true; Avisos = New-Object System.Collections.ArrayList; Imagenes = New-Object System.Collections.ArrayList }
}

function Read-Entrada($Entrada) {
    # El tamano declarado en un ZIP puede mentir: se cuenta lo que realmente sale.
    $s = $Entrada.Open()
    try {
        $ms = New-Object System.IO.MemoryStream
        $buf = New-Object byte[] 81920
        while (($n = $s.Read($buf, 0, $buf.Length)) -gt 0) {
            $ms.Write($buf, 0, $n)
            $script:BytesLeidos += $n
            if ($ms.Length -gt $script:MaxBytesEntrada -or $script:BytesLeidos -gt $script:MaxBytesTotal) { throw 'Supera el limite de tamano permitido (posible zip bomb).' }
        }
        return , $ms.ToArray()
    }
    finally { $s.Dispose() }
}

function ConvertTo-TextoPlano([byte[]]$Bytes) {
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) { return [Text.Encoding]::Unicode.GetString($Bytes, 2, $Bytes.Length - 2) }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) { return [Text.Encoding]::BigEndianUnicode.GetString($Bytes, 2, $Bytes.Length - 2) }
    try { return (New-Object Text.UTF8Encoding($false, $true)).GetString($Bytes).TrimStart([char]0xFEFF) }
    catch { return [Text.Encoding]::GetEncoding(1252).GetString($Bytes) }
}

function ConvertTo-Xml([byte[]]$Bytes) {
    $aj = New-Object System.Xml.XmlReaderSettings
    $aj.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $aj.XmlResolver = $null
    $ms = New-Object System.IO.MemoryStream(, $Bytes)
    $lector = [System.Xml.XmlReader]::Create($ms, $aj)
    try { $x = New-Object System.Xml.XmlDocument; $x.XmlResolver = $null; $x.PreserveWhitespace = $true; $x.Load($lector); return , $x }
    finally { $lector.Dispose(); $ms.Dispose() }
}

function Get-Entrada($Zip, [string]$Nombre) { $Zip.Entries | Where-Object { $_.FullName -eq $Nombre } | Select-Object -First 1 }

# ---------- Word ----------
function Get-TextoWord($Nodo, $Doc) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($h in $Nodo.ChildNodes) {
        switch ($h.LocalName) {
            't'         { [void]$sb.Append($h.InnerText) }
            'delText'   { [void]$sb.Append(" [TEXTO ELIMINADO CON CONTROL DE CAMBIOS: $($h.InnerText)] "); if (-not ($Doc.Avisos -contains 'Contiene texto eliminado con control de cambios que sigue dentro del archivo.')) { [void]$Doc.Avisos.Add('Contiene texto eliminado con control de cambios que sigue dentro del archivo.') } }
            'instrText' { if ($h.InnerText -match 'HYPERLINK') { [void]$sb.Append(" [enlace: $($h.InnerText.Trim())] ") } }
            'tab'       { [void]$sb.Append(' ') }
            'br'        { [void]$sb.Append("`n") }
            'cr'        { [void]$sb.Append("`n") }
            'noBreakHyphen' { [void]$sb.Append('-') }
            'blip'      { [void]$sb.Append(' [IMAGEN] ') }
            'imagedata' { [void]$sb.Append(' [IMAGEN] ') }
            'pPr'       { }
            'rPr'       { }
            'txbxContent' { [void]$sb.Append(' [CUADRO DE TEXTO: ' + ((Get-BloquesWord $h $Doc) -join ' / ') + '] ') }
            'AlternateContent' {
                $rama = $h.ChildNodes | Where-Object { $_.LocalName -eq 'Choice' } | Select-Object -First 1
                if (-not $rama) { $rama = $h.ChildNodes | Where-Object { $_.LocalName -eq 'Fallback' } | Select-Object -First 1 }
                if ($rama) { [void]$sb.Append((Get-TextoWord $rama $Doc)) }
            }
            'r' {
                $t = Get-TextoWord $h $Doc
                $pr = $h.ChildNodes | Where-Object { $_.LocalName -eq 'rPr' } | Select-Object -First 1
                $oculto = $pr -and ($pr.ChildNodes | Where-Object { $_.LocalName -eq 'vanish' -and $_.GetAttribute('val', $_.NamespaceURI) -notmatch '^(?:0|false)$' })
                if ($oculto -and $t.Trim()) {
                    $t = " [TEXTO OCULTO EN EL DOCUMENTO: $t] "
                    if (-not ($Doc.Avisos -contains 'Contiene texto oculto que no se ve al abrirlo en Word.')) { [void]$Doc.Avisos.Add('Contiene texto oculto que no se ve al abrirlo en Word.') }
                }
                [void]$sb.Append($t)
            }
            default     { if ($h.HasChildNodes) { [void]$sb.Append((Get-TextoWord $h $Doc)) } }
        }
    }
    return $sb.ToString()
}

function Get-BloquesWord($Contenedor, $Doc) {
    foreach ($h in $Contenedor.ChildNodes) {
        switch ($h.LocalName) {
            'p' {
                $texto = (Get-TextoWord $h $Doc).Trim()
                if (-not $texto) { ''; continue }
                $pre = ''
                $ppr = $h.ChildNodes | Where-Object { $_.LocalName -eq 'pPr' } | Select-Object -First 1
                if ($ppr) {
                    $est = $ppr.ChildNodes | Where-Object { $_.LocalName -eq 'pStyle' } | Select-Object -First 1
                    if ($est -and $est.GetAttribute('val', $est.NamespaceURI) -match '^(?:heading|t[ií]?tulo|encabezado)\s*([1-6])$') { $pre = ('#' * [int]$Matches[1]) + ' ' }
                    elseif ($ppr.ChildNodes | Where-Object { $_.LocalName -eq 'numPr' }) { $pre = '- ' }
                }
                $pre + $texto
            }
            'tbl' {
                ''
                foreach ($tr in $h.ChildNodes | Where-Object { $_.LocalName -eq 'tr' }) {
                    $c = foreach ($tc in $tr.ChildNodes | Where-Object { $_.LocalName -eq 'tc' }) {
                        ((@(Get-BloquesWord $tc $Doc) | Where-Object { $_ }) -join ' / ') -replace '[\r\n]+', ' / ' -replace '\|', '/'
                    }
                    '| ' + ($c -join ' | ') + ' |'
                }
                ''
            }
            { $_ -in 'sdt', 'sdtContent', 'customXml', 'ins', 'smartTag', 'comment', 'footnote', 'endnote', 'moveTo' } { Get-BloquesWord $h $Doc }
        }
    }
}

function Read-Word($Zip, $Doc) {
    $salida = New-Object System.Collections.ArrayList
    $principal = Get-Entrada $Zip 'word/document.xml'
    if (-not $principal) { throw 'No es un documento Word valido.' }
    $x = ConvertTo-Xml (Read-Entrada $principal)
    $cuerpo = $x.DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq 'body' } | Select-Object -First 1
    [void]$salida.Add(((Get-BloquesWord $cuerpo $Doc) -join "`n"))
    foreach ($parte in @(
            @{ Rx = '^word/header\d*\.xml$'; T = 'Encabezado de pagina' }, @{ Rx = '^word/footer\d*\.xml$'; T = 'Pie de pagina' },
            @{ Rx = '^word/footnotes\.xml$'; T = 'Notas al pie' }, @{ Rx = '^word/endnotes\.xml$'; T = 'Notas finales' },
            @{ Rx = '^word/comments\.xml$'; T = 'Comentarios de revision' })) {
        foreach ($e in $Zip.Entries | Where-Object { $_.FullName -match $parte.Rx }) {
            $t = ((Get-BloquesWord (ConvertTo-Xml (Read-Entrada $e)).DocumentElement $Doc) -join "`n").Trim()
            if ($t) { [void]$salida.Add("`n## [$($parte.T)]`n$t"); if ($parte.T -match 'Comentarios') { [void]$Doc.Avisos.Add('Contiene comentarios de revision.') } }
        }
    }
    foreach ($e in $Zip.Entries | Where-Object { $_.FullName -match '^word/_rels/.*\.rels$' }) {
        $enlaces = (ConvertTo-Xml (Read-Entrada $e)).DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq 'Relationship' -and $_.GetAttribute('TargetMode') -eq 'External' } | ForEach-Object { '- ' + $_.GetAttribute('Target') }
        if ($enlaces) { [void]$salida.Add("`n## [Enlaces externos]`n" + (($enlaces | Select-Object -Unique) -join "`n")) }
    }
    return ($salida -join "`n")
}

# ---------- Excel ----------
function Read-Excel($Zip, $Doc) {
    $compartidas = @()
    $e = Get-Entrada $Zip 'xl/sharedStrings.xml'
    if ($e) { $compartidas = @((ConvertTo-Xml (Read-Entrada $e)).DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq 'si' } | ForEach-Object { ($_.SelectNodes('.//*[local-name()="t" and not(ancestor::*[local-name()="rPh"])]') | ForEach-Object { $_.InnerText }) -join '' }) }
    $rels = @{}
    (ConvertTo-Xml (Read-Entrada (Get-Entrada $Zip 'xl/_rels/workbook.xml.rels'))).DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq 'Relationship' } | ForEach-Object { $rels[$_.GetAttribute('Id')] = $_.GetAttribute('Target') }
    $sb = New-Object System.Text.StringBuilder
    foreach ($hoja in (ConvertTo-Xml (Read-Entrada (Get-Entrada $Zip 'xl/workbook.xml'))).SelectNodes('//*[local-name()="sheet"]')) {
        $id = $hoja.Attributes | Where-Object { $_.LocalName -eq 'id' -and $_.Prefix } | Select-Object -First 1
        $ruta = $rels[$id.Value]
        if ($ruta.StartsWith('/')) { $ruta = $ruta.TrimStart('/') } else { $ruta = 'xl/' + $ruta }
        [void]$sb.AppendLine("`n## Hoja: $($hoja.GetAttribute('name'))`n")
        if ($hoja.GetAttribute('state') -match 'hidden') { [void]$Doc.Avisos.Add("La hoja '$($hoja.GetAttribute('name'))' esta oculta.") }
        $xmlHoja = Get-Entrada $Zip $ruta
        if (-not $xmlHoja) { continue }
        $filas = (ConvertTo-Xml (Read-Entrada $xmlHoja)).SelectNodes('//*[local-name()="row"]')
        if ($filas.Count -gt 2000) { [void]$Doc.Avisos.Add("La hoja '$($hoja.GetAttribute('name'))' tiene $($filas.Count) filas; solo se leyeron 2000.") }
        foreach ($fila in $filas | Select-Object -First 2000) {
            $vals = @{}; $max = -1
            foreach ($c in $fila.ChildNodes | Where-Object { $_.LocalName -eq 'c' }) {
                $col = $max + 1
                if ($c.GetAttribute('r') -match '^([A-Z]+)') { $col = 0; foreach ($ch in $Matches[1].ToCharArray()) { $col = $col * 26 + ([int]$ch - 64) }; $col-- }
                $v = $c.ChildNodes | Where-Object { $_.LocalName -eq 'v' } | Select-Object -First 1
                $t = ''
                if ($c.GetAttribute('t') -eq 's' -and $v) { $t = $compartidas[[int]$v.InnerText] }
                elseif ($c.GetAttribute('t') -eq 'inlineStr') { $t = ($c.SelectNodes('.//*[local-name()="t"]') | ForEach-Object { $_.InnerText }) -join '' }
                elseif ($v) { $t = $v.InnerText }
                $vals[$col] = ($t -replace '[\r\n]+', ' / ' -replace '\|', '/').Trim()
                if ($col -gt $max) { $max = $col }
            }
            if ($max -ge 0 -and $max -lt 200) { [void]$sb.AppendLine('| ' + ((0..$max | ForEach-Object { $vals[$_] }) -join ' | ') + ' |') }
        }
    }
    return $sb.ToString()
}

# ---------- PowerPoint ----------
function Read-PowerPoint($Zip) {
    $sb = New-Object System.Text.StringBuilder
    $partes = $Zip.Entries | Where-Object { $_.FullName -match '^ppt/(?:slides|notesSlides)/[a-zA-Z]+(\d+)\.xml$' } | Sort-Object { [int]([regex]::Match($_.FullName, '(\d+)\.xml$').Groups[1].Value) }, FullName
    foreach ($e in $partes) {
        $num = [regex]::Match($e.FullName, '(\d+)\.xml$').Groups[1].Value
        [void]$sb.AppendLine("`n## " + $(if ($e.FullName -match 'notes') { "Notas de la diapositiva $num" } else { "Diapositiva $num" }))
        foreach ($p in (ConvertTo-Xml (Read-Entrada $e)).SelectNodes('//*[local-name()="p"]')) {
            $t = ($p.SelectNodes('.//*[local-name()="t"]') | ForEach-Object { $_.InnerText }) -join ''
            if ($t.Trim()) { [void]$sb.AppendLine("- $t") }
        }
    }
    return $sb.ToString()
}

# ---------- Despacho ----------
function Read-Contenido([string]$Ruta, [byte[]]$Bytes, [int]$Profundidad = 0) {
    $ext = [IO.Path]::GetExtension($Ruta).ToLowerInvariant()
    $doc = New-Documento $Ruta $ext.TrimStart('.')
    try {
        if ($ext -in '.docx', '.docm', '.dotx', '.xlsx', '.xlsm', '.pptx') {
            $ms = New-Object System.IO.MemoryStream(, $Bytes)
            $zip = New-Object System.IO.Compression.ZipArchive($ms, [System.IO.Compression.ZipArchiveMode]::Read)
            try {
                if ($ext -match 'doc|dot') { $doc.Texto = Read-Word $zip $doc }
                elseif ($ext -match 'xls') { $doc.Texto = Read-Excel $zip $doc }
                else { $doc.Texto = Read-PowerPoint $zip }
                foreach ($e in $zip.Entries | Where-Object { $_.FullName -match '/media/' -and $_.FullName -match $script:RxImagen }) {
                    [void]$doc.Imagenes.Add([pscustomobject]@{ Ext = [IO.Path]::GetExtension($e.FullName).ToLowerInvariant(); Bytes = (Read-Entrada $e) })
                }
                if ($zip.Entries | Where-Object { $_.FullName -match 'vbaProject\.bin$' }) { [void]$doc.Avisos.Add('Contiene macros. No se ejecutaron ni se analizaron.') }
                if ($zip.Entries | Where-Object { $_.FullName -match '/embeddings/' }) { [void]$doc.Avisos.Add('Contiene archivos incrustados que NO se analizaron.') }
                $core = Get-Entrada $zip 'docProps/core.xml'
                if ($core -and (ConvertTo-Xml (Read-Entrada $core)).SelectNodes('//*[local-name()="creator" or local-name()="lastModifiedBy"]').Count) { [void]$doc.Avisos.Add('Los metadatos del archivo guardan nombres de autores.') }
            }
            finally { $zip.Dispose(); $ms.Dispose() }
        }
        elseif ($ext -eq '.zip') {
            if ($Profundidad -ge $script:MaxProfundidad) { throw 'Demasiados comprimidos anidados.' }
            $ms = New-Object System.IO.MemoryStream(, $Bytes)
            $zip = New-Object System.IO.Compression.ZipArchive($ms, [System.IO.Compression.ZipArchiveMode]::Read)
            try {
                if ($zip.Entries.Count -gt $script:MaxEntradas) { throw "El comprimido tiene mas de $($script:MaxEntradas) archivos." }
                foreach ($e in $zip.Entries) {
                    $n = $e.FullName.Replace('\', '/')
                    if ($n.EndsWith('/') -or $n -match $script:RxOmitir) { continue }
                    try { Read-Contenido "$Ruta/$n" (Read-Entrada $e) ($Profundidad + 1) }
                    catch { $d = New-Documento "$Ruta/$n" ''; $d.Leido = $false; [void]$d.Avisos.Add($_.Exception.Message); $d }
                }
            }
            finally { $zip.Dispose(); $ms.Dispose() }
            return
        }
        elseif ($ext -eq '.pdf') {
            $pdftotext = Get-Command pdftotext -ErrorAction SilentlyContinue
            if (-not $pdftotext) { throw 'PDF: no hay lector local instalado. Guardalo como .docx o instala pdftotext (poppler).' }
            $tmp = [IO.Path]::GetTempFileName()
            try {
                [IO.File]::WriteAllBytes($tmp, $Bytes)
                $doc.Texto = (& $pdftotext.Source -layout -enc UTF-8 $tmp - | Out-String)
                if (-not $doc.Texto.Trim()) { throw 'PDF sin texto (probablemente escaneado). Requiere revision humana.' }
            }
            finally { Remove-Item -LiteralPath $tmp -Force -Confirm:$false }
        }
        elseif ($ext -match $script:RxImagen) { [void]$doc.Imagenes.Add([pscustomobject]@{ Ext = $ext; Bytes = $Bytes }); $doc.Texto = '[IMAGEN]' }
        elseif ($Ruta -match $script:RxTexto -or $Ruta -match '(?:^|[\\/])(?:\.env[^\\/]*|Dockerfile|README|LICENSE)$') { $doc.Texto = ConvertTo-TextoPlano $Bytes }
        elseif ($ext -in '.doc', '.xls', '.ppt', '.rtf', '.odt') { throw "Formato $ext no soportado. Guardalo como .docx/.xlsx/.pptx." }
        elseif ($ext -in '.rar', '.7z', '.gz', '.tar') { throw "Formato $ext no soportado. Vuelve a comprimirlo como .zip." }
        else { throw "Tipo de archivo no reconocido ($ext)." }
    }
    catch { $doc.Leido = $false; $doc.Texto = ''; [void]$doc.Avisos.Add($_.Exception.Message) }
    return $doc
}

function Read-Origen([string]$Ruta) {
    $item = Get-Item -LiteralPath $Ruta -Force
    if ($item.PSIsContainer) {
        $base = $item.FullName.TrimEnd('\', '/')
        foreach ($f in Get-ChildItem -LiteralPath $base -Recurse -File -Force) {
            $rel = $f.FullName.Substring($base.Length + 1).Replace('\', '/')
            if ($rel -match $script:RxOmitir) { continue }
            if ($f.Length -gt $script:MaxBytesEntrada) { $d = New-Documento $rel ''; $d.Leido = $false; [void]$d.Avisos.Add('Supera 50 MB.'); $d; continue }
            Read-Contenido $rel ([IO.File]::ReadAllBytes($f.FullName))
        }
    }
    else { Read-Contenido $item.Name ([IO.File]::ReadAllBytes($item.FullName)) }
}
