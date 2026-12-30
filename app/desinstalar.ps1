# Remove o Pangloss: programas, modelos, atalhos e registro do Windows.
# As configurações, as conversas e a senha do Gmail ficam guardadas para uma volta, a não ser que se peça para apagar tudo.
param([string]$Pasta = (Split-Path $PSScriptRoot), [switch]$SemPergunta, [switch]$Tudo, [string]$Lingua)
. (Join-Path $PSScriptRoot 'comum.ps1')
$Instalador = $true   # janelas com o ícone da engrenagem
$Raiz = [IO.Path]::GetFullPath($Pasta).TrimEnd('\')
Set-Idioma $Lingua $Raiz   # agora: daqui a pouco a configuração que diz a língua pode ter sido apagada
Set-Location $env:SystemRoot
[Environment]::CurrentDirectory = $env:SystemRoot   # não segurar a pasta que vai ser apagada

function Show-Aviso([string]$Texto, [switch]$Aviso) {
    if ($SemPergunta) { Write-Host $Texto; return }
    [void](Show-Caixa $Texto -Aviso:$Aviso)
}

if (-not $SemPergunta) { Initialize-Janelas; [void](Get-Icone) }
if (-not (Test-Instalacao $Raiz)) { Show-Aviso (T 'desinstalar.nao_achei' $Raiz); exit 1 }
for ($i = 0; $i -lt 3 -and ($instalando = Test-Instalando $Raiz); $i++) { Start-Sleep -Seconds 1 }
if ($instalando) { Show-Aviso (T 'desinstalar.instalando') -Aviso; exit 1 }
if (-not $SemPergunta) {
    $r = Show-PerguntaApagar $Raiz
    if (-not $r) { exit 2 }
    $Tudo = $r -eq 'tudo'
}

Stop-Bandeja $Raiz   # senão ela religaria o que vamos desligar
# 1. Desligar pelo caminho normal e, se algo restar, encerrar só o que mora nesta pasta.
if (Test-Path -LiteralPath (Join-Path $Raiz 'programas\webui\Scripts\python.exe')) {
    try { $p = Start-Servicos $Raiz @('parar'); if (-not $p.WaitForExit(120000)) { $p.Kill() } } catch {}
}
for ($i = 0; $i -lt 5; $i++) {
    $restantes = @(Get-ProcessosDaPasta $Raiz | Where-Object ProcessId -ne $PID)
    if (-not $restantes) { break }
    $restantes | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Seconds 1
}

# 2. Atalhos e lista de programas do Windows, só se forem desta instalação.
Remove-Atalhos $Raiz
Get-InicioDaPasta $Raiz | ForEach-Object { Remove-ItemProperty -Path $ChaveInicio -Name $_ -Force }
# As notificações: o nome e o ícone que o Bandeja.cs registra, e a preferência que o Windows guarda.
'Classes\AppUserModelId\Pangloss', 'Microsoft\Windows\CurrentVersion\Notifications\Settings\Pangloss' | ForEach-Object { Remove-Item -Path "HKCU:\Software\$_" -Recurse -Force -ErrorAction SilentlyContinue }
$registrada = (Get-ItemProperty -Path $ChaveWindows -ErrorAction SilentlyContinue).InstallLocation -eq $Raiz
if ($registrada) { Remove-Item -Path $ChaveWindows -Recurse -Force }

# 3. A pasta inteira, ou só o que é do programa.
$dados = Join-Path $Raiz 'dados'
# Só o que o programa criou sai. Qualquer outra coisa nesta pasta é do usuário e fica, mesmo com -Tudo.
$nossos = @('app', 'programas', 'modelos', 'registro', 'cache', 'antes', 'uninstall.exe' | ForEach-Object { Join-Path $Raiz $_ })
if ($Tudo) {
    # Do navegador ficam só os arquivos baixados; as anotações dele (page-*, console-*) saem.
    $nossos += @(Get-ChildItem -LiteralPath $dados -Force -ErrorAction SilentlyContinue | Where-Object Name -ne 'navegador' | ForEach-Object FullName)
    $nossos += @(Get-ChildItem -LiteralPath (Join-Path $dados 'navegador') -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(page|console)-.*\.(yml|yaml|md|log|png|jpeg)$' -or $_.Name -like '.*' } | ForEach-Object FullName)
} else {
    $ficam = 'config.json', 'sem-inicio', 'gmail.bin', 'segredo', 'openwebui', 'navegador'
    # Sem conversas nem senha, a configuração ainda é a de fábrica: não há o que guardar.
    if (-not (Test-Path -LiteralPath (Join-Path $dados 'openwebui\webui.db')) -and -not (Test-Path -LiteralPath (Join-Path $dados 'gmail.bin'))) { $ficam = @('navegador') }
    $nossos += @(Get-ChildItem -LiteralPath $dados -Force -ErrorAction SilentlyContinue | Where-Object Name -notin $ficam | ForEach-Object FullName)
    $nossos += Join-Path $dados 'openwebui\cache'
}
# A IA pode ter criado arquivos do usuário na "casa": só saem as pastas das ferramentas.
$nossos += @(Get-ChildItem -LiteralPath (Join-Path $Raiz 'casa') -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -in 'Temp', 'AppData' -or $_.Name -like '.*' } | ForEach-Object FullName)
foreach ($n in $nossos) {
    if (Test-Path -LiteralPath $n -PathType Container) { [void](Remove-Pasta $n) } else {
        # O instalador pode ter acabado de fechar, ou o antivírus pode estar olhando o arquivo: espera um pouco.
        for ($i = 0; $i -lt 10 -and (Test-Path -LiteralPath $n); $i++) { if ($i) { Start-Sleep -Milliseconds 500 }; Remove-Item -LiteralPath $n -Force -ErrorAction SilentlyContinue }
    }
}
foreach ($v in (Join-Path $dados 'navegador'), $dados, (Join-Path $Raiz 'casa')) {
    if ((Test-Path -LiteralPath $v) -and -not (Get-ChildItem -LiteralPath $v -Force | Select-Object -First 1)) { [void](Remove-Pasta $v) }
}
$vazia = -not (Get-ChildItem -LiteralPath $Raiz -Force | Where-Object Name -ne '.pangloss' | Select-Object -First 1)
if ($vazia) { $Tudo = $true; [void](Remove-Pasta $Raiz) }
if ($Tudo) {
    # A marca só sai se tudo nosso saiu: sem ela não daria para tentar de novo.
    if (-not $vazia -and -not ($nossos | Where-Object { Test-Path -LiteralPath $_ })) { Remove-Item -LiteralPath (Join-Path $Raiz '.pangloss') -Force -ErrorAction SilentlyContinue }
    if ((Get-ItemProperty -Path $ChaveGuardado -ErrorAction SilentlyContinue).Pasta -eq $Raiz) { Remove-Item -Path $ChaveGuardado -Recurse -Force }
} elseif ($registrada) {
    # Para o instalador achar esta pasta sozinho se a pessoa voltar.
    New-Item -Path $ChaveGuardado -Force | Out-Null
    New-ItemProperty -Path $ChaveGuardado -Name Pasta -Value $Raiz -PropertyType String -Force | Out-Null
}

# 4. Conferir de verdade, em vez de supor.
$sobras = @()
if ($vazia) { if (Test-Path -LiteralPath $Raiz) { $sobras += $Raiz } } else { $sobras += @($nossos | Where-Object { Test-Path -LiteralPath $_ }) }
$sobras += @(Get-AtalhosDaPasta $Raiz)
if ((Get-ItemProperty -Path $ChaveWindows -ErrorAction SilentlyContinue).InstallLocation -eq $Raiz) { $sobras += $ChaveWindows }
$sobras += @(Get-InicioDaPasta $Raiz | ForEach-Object { "$ChaveInicio\$_" })
$sobras += @(Get-ProcessosDaPasta $Raiz | ForEach-Object { T 'desinstalar.aberto' $_.Name })
if ($sobras) {
    Show-Aviso (T 'desinstalar.sobras' ($sobras -join "`n")) -Aviso
    exit 1
}
Show-Aviso $(if ($vazia) { T 'desinstalar.tudo' } elseif ($Tudo) { T 'desinstalar.arquivos' $Raiz } else { T 'desinstalar.guardado' $Raiz })
exit 0
