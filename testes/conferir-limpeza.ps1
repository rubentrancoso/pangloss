# Prova da limpeza: fotografa o computador antes de instalar e mostra o que ficou depois de desinstalar.
# Lê só nomes de pastas, atalhos, registro, tarefas e portas. Não abre arquivos, não apaga nada e não usa a internet.
param([string]$Foto = (Join-Path $PSScriptRoot "foto-$env:COMPUTERNAME.txt"))
$ErrorActionPreference = 'SilentlyContinue'
$u = $env:USERPROFILE

function Get-Foto {
    $pastas = $u, $env:LOCALAPPDATA, $env:APPDATA, "$u\AppData\LocalLow", "$env:LOCALAPPDATA\Programs", "$env:LOCALAPPDATA\Microsoft", "$u\.cache", "$u\.ollama",
        "$env:LOCALAPPDATA\Ollama", "$env:LOCALAPPDATA\uv", "$env:APPDATA\uv", "$env:APPDATA\Python", [Environment]::GetFolderPath('Programs'),
        [Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'), $env:TEMP, "$env:SystemDrive\", $env:ProgramData, $env:ProgramFiles
    foreach ($p in $pastas) { Get-ChildItem -LiteralPath $p -Force | ForEach-Object { "Arquivo ou pasta: $($_.FullName)" } }
    foreach ($k in 'HKCU:\Software', 'HKCU:\Software\Python', 'HKCU:\Software\Classes', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall') { Get-ChildItem $k | ForEach-Object { "Registro: $($_.Name)" } }
    foreach ($k in 'HKCU:\Environment', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run') { (Get-Item $k).Property | ForEach-Object { "Registro: $k -> $_" } }
    [Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ } | ForEach-Object { "PATH: $_" }
    Get-ScheduledTask | ForEach-Object { "Tarefa: $($_.TaskPath)$($_.TaskName)" }
    Get-NetTCPConnection -State Listen | Where-Object { $_.LocalPort -ge 28000 -and $_.LocalPort -lt 29500 } | ForEach-Object { "Porta aberta: $($_.LocalPort)" }
}

$agora = @(Get-Foto | Sort-Object -Unique)
if (-not (Test-Path -LiteralPath $Foto)) {
    $agora | Set-Content -LiteralPath $Foto -Encoding UTF8
    if (-not (Test-Path -LiteralPath $Foto)) { Write-Host "Não consegui guardar a foto em $Foto. Copie a pasta testes para o computador e tente de novo." -ForegroundColor Red; exit 2 }
    Write-Host "Foto de ANTES guardada ($($agora.Count) itens).`n`nAgora instale, use e desinstale o Pangloss. Depois rode este arquivo de novo." -ForegroundColor Green
    exit 0
}
$antes = New-Object 'Collections.Generic.HashSet[string]' (, [string[]](Get-Content -LiteralPath $Foto -Encoding UTF8))
$novo = @($agora | Where-Object { -not $antes.Contains($_) })
$cara = 'pangloss|ollama|open.?webui|playwright|windows.?mcp|huggingface|msedge\w*_BITS|\\uv(\\|$)|^Porta'
$nosso = @($novo | Where-Object { $_ -match $cara })
$outros = @($novo | Where-Object { $_ -notmatch $cara })
if ($nosso) { Write-Host 'Apareceu isto, com cara de Pangloss:' -ForegroundColor Red; $nosso } else { Write-Host 'Não sobrou nada com cara de Pangloss.' -ForegroundColor Green }
if ($outros) { Write-Host "`nTambém apareceu isto desde a primeira foto. O normal é ser de outros programas, mas confira:" -ForegroundColor Yellow; $outros }
if ($nosso) { exit 1 }
