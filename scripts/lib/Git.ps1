function Get-Git {
    # Git del PATH, instalacion normal o el que trae GitHub Desktop.
    $c = Get-Command git -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $rutas = @("$env:ProgramFiles\Git\cmd\git.exe", "$env:LOCALAPPDATA\Programs\Git\cmd\git.exe", "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe")
    $g = Get-Item $rutas -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($g) { return $g.FullName }
    return $null
}
