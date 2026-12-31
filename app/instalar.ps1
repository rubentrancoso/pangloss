# Instala o Pangloss em uma única pasta, sem precisar de administrador.
# Pode ser rodado de novo: continua de onde parou, conserta ou atualiza.
# Exemplo sem janela: powershell -ExecutionPolicy Bypass -File instalar.ps1 -Modelo qwen3.5:4b
param(
    [string]$Pasta = (Join-Path $env:LOCALAPPDATA 'Pangloss'),
    [string]$Modelo,
    [string]$Progresso,      # arquivo que a janela lê para mostrar o andamento
    [string]$Lingua,         # pt, en ou de; sem isto, a da instalação que já existe ou a do Windows
    [string]$Ensaio,         # só para testes: cache do uv já existente; não usa a internet
    [switch]$SemAtalhos,
    [ValidateSet('', 'sim', 'nao')][string]$Ajudar,   # enviar dados técnicos para melhorar o programa; sem isto, fica como estava (desligado, se for a primeira vez)
    [switch]$Atualizar,      # versão nova por cima: mantém modelo e atalhos; no fim a IA fica ligada
    [switch]$Desfazer        # devolve a versão anterior de uma atualização que foi interrompida
)
. (Join-Path $PSScriptRoot 'comum.ps1')
$ProgressPreference = 'SilentlyContinue'
try { $Raiz = [IO.Path]::GetFullPath($Pasta).TrimEnd('\') } catch { $Raiz = '' }   # caminho que o Windows não aceita: recusado na conferência
Set-Idioma $Lingua $Raiz
# Combine e não Join-Path: uma unidade que não existe tem de chegar até a conferência, que explica o motivo.
$registro = [IO.Path]::Combine("$Raiz\", 'registro\instalacao.log')
$versoes = Read-Json (Join-Path $PSScriptRoot 'versoes.json')
$modelos = Read-Json (Join-Path $PSScriptRoot 'modelos.json')
$programas = [IO.Path]::Combine($Raiz, 'programas')
$cache = [IO.Path]::Combine($Raiz, 'cache')
$antes = [IO.Path]::Combine("$Raiz\", 'antes')   # a versão anterior, guardada até a nova funcionar
$marcaAntes = [IO.Path]::Combine($antes, 'em-andamento')
$script:trocando = $false
$Etapas = 10
$script:etapa = 0
$script:texto = ''
$script:pesos = 20, 20, 100, $versoes.gravados_mb.webui, $versoes.gravados_mb.windows, $versoes.baixar.ollama.tamanho_mb, 20, 4000, 800, 300   # tamanho aproximado de cada etapa, para a barra andar por igual

function Show-Andamento([double]$Feito = 0, [double]$Total = 0, [switch]$SoBarra) {
    if (-not $Progresso) { return }
    $n = $script:etapa - 1
    # 1.0 e não 1: com número inteiro o PowerShell arredonda a conta e a barra não anda.
    $parte = $(if ($Total) { [math]::Min(1.0, $Feito / $Total) } else { 0.0 })
    $feitas = 0.0; for ($i = 0; $i -lt $n; $i++) { $feitas += $script:pesos[$i] }
    $geral = ($feitas + $parte * $script:pesos[$n]) / ($script:pesos | Measure-Object -Sum).Sum
    if ($SoBarra) { $Feito = $Total = 0 }   # o que andou foi tempo, e não MB
    try { Write-Json $Progresso @{ etapa = $script:etapa; etapas = $Etapas; texto = $script:texto; feito = $Feito; total = $Total; geral = $geral } } catch {}
}
function Step-Etapa([string]$Texto) {
    $script:etapa++; $script:texto = $Texto
    Write-Host "[$($script:etapa)/$Etapas] $Texto"
    Show-Andamento
}
function Add-Registro([string]$Texto) {
    # O texto técnico fica só aqui; na tela vai uma frase simples na língua do usuário.
    try { Add-Content -LiteralPath $registro -Value $Texto -Encoding UTF8 } catch {}
}
function Get-Motivo([string]$Saida) {
    if ($Saida -match 'os error 112\b|ENOSPC|not enough space|no space left|disk is full') { 'erro.disco_cheio' }
    elseif ($Saida -match 'dns error|error sending request|failed to fetch|failed to download|connection (reset|refused|closed|aborted)|timed out|ENOTFOUND|ECONN|ETIMEDOUT|EAI_AGAIN|ERR_SOCKET|network connectivity') { 'erro.internet' }
    elseif ($Saida -match 'os error (5|32)\b|EPERM|EBUSY|EACCES|access is denied') { 'erro.bloqueado' }
}
function Invoke-Peca([string]$Programa, [string[]]$Lista, [double]$Mb = 0) {
    for ($vez = 1; ; $vez++) {
        $p = Start-Oculto $Programa $Lista $Raiz
        # O programa não informa quanto falta. Mostramos quanto ele já gravou, perto do total esperado.
        while (-not $p.WaitForExit(1000)) {
            if ($Mb -and $Progresso) { try { Show-Andamento ([math]::Min($Mb, (Get-CimInstance Win32_Process -Filter "ProcessId=$($p.Id)" -Property WriteTransferCount).WriteTransferCount / 1MB)) $Mb } catch {} }
        }
        $p.WaitForExit()
        $tudo = $p.Saida.Result + $p.Erro.Result
        Add-Registro "== $Programa $($Lista -join ' ')`r`n$tudo"
        if (-not $p.ExitCode) { return }
        $motivo = Get-Motivo $tudo
        # Queda curta da internet: tenta mais duas vezes sozinho. O que já baixou está guardado.
        if ($motivo -eq 'erro.internet' -and $vez -lt 3) { Start-Sleep -Seconds (5 * $vez); continue }
        if ($motivo) { throw (New-Aviso (T $motivo)) }
        throw (New-Aviso (T 'erro.peca' $registro))
    }
}
function Get-Arquivo([string]$Url, [string]$Destino, [string]$Sha256, [double]$Mb) {
    if ((Test-Path -LiteralPath $Destino) -and (Get-FileHash -LiteralPath $Destino -Algorithm SHA256).Hash -eq $Sha256) { return }
    if ($Ensaio) { throw (New-Aviso (T 'erro.ensaio' $Destino)) }
    New-Item -ItemType Directory -Force (Split-Path $Destino) | Out-Null
    $parcial = "$Destino.parcial"
    for ($i = 1; $i -le 6; $i++) {
        if ($i -gt 1) { Start-Sleep -Seconds (2 * $i) }
        $p = Start-Oculto "$env:SystemRoot\System32\curl.exe" @('-fsSL', '--connect-timeout', '30', '--speed-limit', '1000', '--speed-time', '60', '-C', '-', '-w', '%{http_code}', '-o', $parcial, $Url)
        while (-not $p.WaitForExit(700)) {
            if (Test-Path -LiteralPath $parcial) { Show-Andamento ((Get-Item -LiteralPath $parcial).Length / 1MB) $Mb }
        }
        $p.WaitForExit()
        $codigo = $p.ExitCode; $http = $p.Saida.Result.Trim()
        if ($codigo) { Add-Registro "== curl $Url`r`n$codigo $http $($p.Erro.Result)" }
        if (Test-Path -LiteralPath $parcial) {
            if ((Get-FileHash -LiteralPath $parcial -Algorithm SHA256).Hash -eq $Sha256) { Move-Item -LiteralPath $parcial -Destination $Destino -Force; return }
            # Terminou, mas o conteúdo não confere (ou não dá para continuar dele): descarta e baixa do zero.
            if ($codigo -in 0, 33 -or $http -eq '416') { Remove-Item -LiteralPath $parcial -Force }
        }
        if ($codigo -eq 23) { break }   # não conseguiu gravar no disco: repetir não resolve
    }
    if ($codigo -eq 23) { throw (New-Aviso (T $(if ((Get-Livre) -lt 1) { 'erro.disco_cheio' } else { 'erro.bloqueado' }))) }
    throw (New-Aviso (T $(if ($codigo -in 0, 22, 33) { 'erro.servidor' } else { 'erro.internet' })))
}
function Get-Livre { [math]::Floor((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Raiz))).AvailableFreeSpace / 1GB) }
function Move-Pasta([string]$De, [string]$Para) {
    # Só troca o nome, na mesma unidade: ou vai inteira, ou não vai. Um antivírus pode segurar a pasta por instantes.
    for ($i = 0; ; $i++) {
        try { [IO.Directory]::Move($De, $Para); return } catch { if ($i -ge 7) { throw (New-Aviso (T 'erro.fechar_programa')) } }
        Start-Sleep -Seconds 2
    }
}
function Start-Troca {
    # Guarda a versão que funciona. A marca é gravada por último: sem ela, "antes" é só uma sobra.
    if (-not (Test-Path -LiteralPath $marcaAntes)) {
        if (-not (Remove-Pasta $antes)) { throw (New-Aviso (T 'erro.fechar_programa')) }
        New-Item -ItemType Directory -Force (Join-Path $antes 'programas') | Out-Null
        foreach ($a in 'dados\ligado.json', 'dados\config.json', '.pangloss') {
            $de = Join-Path $Raiz $a
            if (Test-Path -LiteralPath $de) { Copy-Item -LiteralPath $de -Destination $antes }
        }
        [IO.File]::WriteAllText($marcaAntes, $versoes.produto)
    }
    # Se a luz caiu numa tentativa anterior, o que ela guardou continua valendo, menos a cópia das conversas.
    $script:trocando = $true
    if (-not (Remove-Pasta (Join-Path $antes 'openwebui'))) { throw (New-Aviso (T 'erro.fechar_programa')) }
}
function Save-Conversas {
    # A versão nova pode mudar o formato do arquivo das conversas: a cópia é o que permite voltar.
    $parcial = Join-Path $antes 'openwebui.parcial'
    if (-not (Remove-Pasta $parcial)) { throw (New-Aviso (T 'erro.fechar_programa')) }
    New-Item -ItemType Directory -Force $parcial | Out-Null
    Get-ChildItem -Path (Join-Path ([Management.Automation.WildcardPattern]::Escape($Raiz)) 'dados\openwebui\webui.db*') -File | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $parcial }
    Move-Pasta $parcial (Join-Path $antes 'openwebui')
}
function Undo-Troca {
    # Devolve tudo ao que era. Pode ser repetido: o que já voltou não está mais em "antes".
    Stop-Bandeja $Raiz
    for ($i = 0; $i -lt 5; $i++) {
        $nossos = @(Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -ne $PID -and $_.ExecutablePath -and $_.ExecutablePath.StartsWith("$Raiz\", 'OrdinalIgnoreCase') })
        if (-not $nossos) { break }
        $nossos | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Seconds 1
    }
    $voltar = @(Get-ChildItem -LiteralPath (Join-Path $antes 'programas') -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object { , @($_.FullName, (Join-Path $programas $_.Name)) })
    if (Test-Path -LiteralPath (Join-Path $antes 'app')) { $voltar += , @((Join-Path $antes 'app'), (Join-Path $Raiz 'app')) }
    foreach ($v in $voltar) {
        if (-not (Remove-Pasta $v[1])) { throw (New-Aviso (T 'erro.fechar_programa')) }
        Move-Pasta $v[0] $v[1]
    }
    $copia = Join-Path $antes 'openwebui'
    if (Test-Path -LiteralPath (Join-Path $copia 'webui.db')) {
        $vivas = Join-Path $Raiz 'dados\openwebui'
        Get-ChildItem -LiteralPath $vivas -File | Where-Object Name -like 'webui.db*' | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }
        Get-ChildItem -LiteralPath $copia -File | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $vivas -Force }
    }
    foreach ($a in @{ 'config.json' = 'dados\config.json'; '.pangloss' = '.pangloss' }.GetEnumerator()) {
        $de = Join-Path $antes $a.Key
        if (Test-Path -LiteralPath $de) { Copy-Item -LiteralPath $de -Destination (Join-Path $Raiz $a.Value) -Force }
    }
    # Estava ligada? O ícone vê este arquivo e religa sozinho.
    $ligado = Join-Path $Raiz 'dados\ligado.json'
    Remove-Item -LiteralPath $ligado -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath (Join-Path $antes 'ligado.json')) { Copy-Item -LiteralPath (Join-Path $antes 'ligado.json') -Destination $ligado }
    if (-not $SemAtalhos -and (Test-Registrada)) { New-ItemProperty -Path $ChaveWindows -Name DisplayVersion -Value (Read-Json (Join-Path $Raiz '.pangloss')).versao -PropertyType String -Force | Out-Null }
    Remove-Item -LiteralPath $marcaAntes -Force
    [void](Remove-Pasta $antes)
    $script:trocando = $false
}
function Test-Registrada { (Get-ItemProperty -Path $ChaveWindows -ErrorAction SilentlyContinue).InstallLocation -eq $Raiz }
function Install-Parte([string]$Nome, [string]$Versao, [scriptblock]$Como) {
    # Cada peça ganha uma marca quando fica pronta. Sem a marca certa, é refeita do zero.
    $destino = Join-Path $programas $Nome
    $marca = Join-Path $destino '.versao'
    if ((Test-Path -LiteralPath $marca) -and ([IO.File]::ReadAllText($marca) -eq $Versao)) { return }
    # Numa atualização, a peça que funcionava é guardada em vez de apagada.
    $guardada = Join-Path $antes "programas\$Nome"
    if ($script:trocando -and (Test-Path -LiteralPath $marca) -and -not (Test-Path -LiteralPath $guardada)) { Move-Pasta $destino $guardada }
    elseif (-not (Remove-Pasta $destino)) { throw (New-Aviso (T 'erro.fechar_programa')) }
    New-Item -ItemType Directory -Force $destino | Out-Null
    & $Como $destino
    [IO.File]::WriteAllText($marca, $Versao)
}
function Expand-Peca([string]$Nome, [string]$Destino, [int]$Tirar = 0) {
    $b = $versoes.baixar.$Nome
    $zip = Join-Path $cache "$Nome.zip"
    Get-Arquivo $b.url $zip $b.sha256 $b.tamanho_mb
    Invoke-Peca "$env:SystemRoot\System32\tar.exe" @('-xf', $zip, '-C', $Destino, '--strip-components', "$Tirar")
    Remove-Item -LiteralPath $zip -Force
}
function New-Ambiente([string]$Destino, [string]$Python, [string]$Requisitos, [double]$Mb) {
    $uv = Join-Path $programas 'uv\uv.exe'
    Invoke-Peca $uv @('venv', '--allow-existing', '--python', $Python, $Destino)
    Invoke-Peca $uv @('pip', 'install', '--python', (Join-Path $Destino 'Scripts\python.exe'), '--require-hashes', '--only-binary', ':all:', '-r', (Join-Path $Raiz "app\$Requisitos")) $Mb
}
function Assert-Servicos($P) {
    # servicos.py já responde com a frase pronta, na língua do usuário.
    if (-not $P.ExitCode) { return }
    $frase = $P.Erro.Result.Trim()
    Add-Registro "== servicos.py ($($P.ExitCode))`r`n$frase"
    if (-not $frase -or $frase -match 'Traceback') { $frase = T 'erro.inesperado' $registro }
    throw (New-Aviso $frase)
}
function Get-Marca([string]$Arquivo, [string]$Extra) { "$Extra " + (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $Arquivo) -Algorithm SHA256).Hash }
function Test-Mudou([string]$Nome, [string]$Versao) {
    $marca = Join-Path $programas "$Nome\.versao"
    -not (Test-Path -LiteralPath $marca) -or [IO.File]::ReadAllText($marca) -ne $Versao
}

function Set-Atalhos {
    # O atalho abre o próprio Pangloss, que abre a conversa. Ao atualizar, um atalho que a pessoa apagou não volta.
    $shell = New-Object -ComObject WScript.Shell
    if ($Atualizar) { $lista = @(Get-AtalhosDaPasta $Raiz) }
    else { Remove-Atalhos $Raiz; $lista = @(Get-Atalhos) }   # os de antes podem ter o nome em outra língua
    foreach ($a in $lista) {
        $s = $shell.CreateShortcut($a)
        # Se já houver um atalho do usuário com este nome, que não seja nosso, ele fica como está.
        if ((Test-Path -LiteralPath $a) -and "$($s.TargetPath) $($s.Arguments)" -notmatch 'app\\(painel\.ps1|Pangloss\.exe)') { continue }
        $s.TargetPath = Join-Path $Raiz 'app\Pangloss.exe'; $s.Arguments = ''
        $s.WorkingDirectory = $env:SystemRoot; $s.WindowStyle = 1; $s.Description = T 'instalar.atalho'
        $s.IconLocation = "$Raiz\app\icone.ico,0"
        $s.Save()
    }
}

if ($Desfazer) {
    try {
        if ((Test-Instalacao $Raiz) -and (Test-Path -LiteralPath $marcaAntes)) { Undo-Troca }
        if (-not $SemAtalhos) { Start-Bandeja $Raiz }
        exit 0
    } catch { Add-Registro ($_ | Out-String); exit 1 }
}

try {
    # ---- 1. Conferir antes de tocar em qualquer coisa
    Step-Etapa (T 'etapa.conferir')
    if (-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { throw (New-Aviso (T 'erro.64bits')) }
    if ([Environment]::OSVersion.Version.Build -lt 17763) { throw (New-Aviso (T 'erro.windows')) }
    if ($Raiz.Length -gt 70) { throw (New-Aviso (T 'erro.caminho_longo')) }
    if ($Raiz -match '^\\\\' -or $Raiz.Length -lt 5 -or -not [IO.Directory]::Exists([IO.Path]::GetPathRoot($Raiz))) { throw (New-Aviso (T 'erro.disco_local')) }
    if ($Raiz -match '\\OneDrive') { throw (New-Aviso (T 'erro.onedrive')) }
    if ((Test-Path -LiteralPath $Raiz) -and -not (Test-Instalacao $Raiz) -and (Get-ChildItem -LiteralPath $Raiz -Force | Select-Object -First 1)) {
        throw (New-Aviso (T 'erro.pasta_ocupada' $Raiz))
    }
    $maquina = Get-Maquina
    if ($Atualizar -and -not (Test-Instalacao $Raiz)) { throw (New-Aviso (T 'erro.inesperado_simples')) }
    $modeloAntes = [string](Read-Json (Join-Path $Raiz 'dados\config.json')).modelo
    if ($Atualizar -and -not $Modelo) { $Modelo = $modeloAntes }
    if (-not $Modelo) { $Modelo = Get-ModeloSugerido $maquina }
    $ficha = $modelos | Where-Object id -eq $Modelo
    if (-not $ficha -and $Modelo -notmatch '^[\w.\-/]+:[\w.\-]+$') { throw (New-Aviso (T 'erro.modelo' $Modelo)) }
    $baixado = Test-Baixado $Raiz $Modelo
    if ($baixado) { $script:pesos[7] = 20 } elseif ($ficha) { $script:pesos[7] = $ficha.gb * 1000 }
    # Peça grande nova: durante a troca, a antiga e a nova ocupam lugar ao mesmo tempo.
    $novo = (Test-Mudou 'webui' (Get-Marca 'requisitos-webui.txt' $versoes.python_webui)) -or (Test-Mudou 'ollama' $versoes.baixar.ollama.versao)
    $precisa = $(if ($novo) { 14 } else { 3 }) + $(if ($ficha -and -not $baixado) { $ficha.gb } else { 0 })
    try { $livre = Get-Livre } catch { throw (New-Aviso (T 'erro.disco_local')) }
    if ($livre -lt $precisa) { throw (New-Aviso (T 'erro.espaco' ([math]::Ceiling($precisa)) $livre)) }

    # ---- 2. Pasta, marca, atalhos. A limpeza já funciona a partir daqui, mesmo se a instalação parar no meio.
    Step-Etapa (T 'etapa.pasta')
    Stop-Bandeja $Raiz   # senão ela religaria o que vamos desligar
    Close-Conversa $Raiz   # a página é da versão que vai sair; quem abre a nova é a janela do instalador
    $registrar = -not $SemAtalhos -and (-not $Atualizar -or (Test-Registrada))
    # Já existe uma versão completa aqui: daqui em diante, se algo falhar, ela volta como estava.
    $completa = (Test-Instalacao $Raiz) -and (Test-Path -LiteralPath (Join-Path $Raiz 'uninstall.exe')) -and (Test-Path -LiteralPath (Join-Path $programas 'webui\.versao'))
    if ($completa -or (Test-Path -LiteralPath $marcaAntes)) { Start-Troca }
    if ((Test-Instalacao $Raiz) -and (Test-Path -LiteralPath (Join-Path $Raiz 'dados\processos.json')) -and (Test-Path -LiteralPath (Join-Path $programas 'webui\Scripts\python.exe'))) {
        $p = Start-Servicos $Raiz @('parar'); $p.WaitForExit()
        Assert-Servicos $p
    }
    # Nada da versão anterior pode continuar na memória enquanto a nova entra.
    for ($i = 0; $i -lt 5; $i++) {
        $restam = @(Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -ne $PID -and $_.ExecutablePath -and $_.ExecutablePath.StartsWith("$programas\", 'OrdinalIgnoreCase') })
        if (-not $restam) { break }
        Add-Registro ("Ainda na memória, encerrando: " + (($restam | ForEach-Object { "$($_.Name) $([int]($_.WorkingSetSize / 1MB)) MB" }) -join ', '))
        $restam | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 500
    }
    if ($script:trocando) { Add-Registro "Versão anterior desligada: $(if ($restam) { "$($restam.Count) programas ainda na memória" } else { 'nenhum programa dela na memória' })." }
    try { New-Item -ItemType Directory -Force $Raiz | Out-Null }
    catch [UnauthorizedAccessException] { throw (New-Aviso (T 'erro.sem_permissao' $Raiz)) }
    foreach ($d in 'app', 'programas', 'dados', 'modelos', 'registro', 'cache', 'casa\Temp') { New-Item -ItemType Directory -Force (Join-Path $Raiz $d) | Out-Null }
    Write-Json (Join-Path $Raiz '.pangloss') @{ id = 'pangloss'; versao = $versoes.produto }
    if ($PSScriptRoot -ne (Join-Path $Raiz 'app')) {
        if ($script:trocando -and (Test-Path -LiteralPath (Join-Path $Raiz 'app\comum.ps1')) -and -not (Test-Path -LiteralPath (Join-Path $antes 'app'))) { Move-Pasta (Join-Path $Raiz 'app') (Join-Path $antes 'app') }
        elseif (-not (Remove-Pasta (Join-Path $Raiz 'app'))) { throw (New-Aviso (T 'erro.fechar_programa')) }
        Copy-Item -LiteralPath $PSScriptRoot -Destination (Join-Path $Raiz 'app') -Recurse
    }
    # O .exe já traz o ícone ao lado do relógio pronto; pela pasta do projeto (Instalar.cmd) ele é compilado agora.
    $bandeja = Join-Path $Raiz 'app\Pangloss.exe'
    $compilar = Join-Path (Split-Path $PSScriptRoot) 'empacotador\compilar-bandeja.ps1'
    if (-not (Test-Path -LiteralPath $bandeja) -and (Test-Path -LiteralPath $compilar)) { Invoke-Peca $PowerShellExe @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $compilar, '-Saida', $bandeja) }
    if (-not (Test-Path -LiteralPath $bandeja)) { Add-Registro "Falta $bandeja"; throw (New-Aviso (T 'erro.peca' $registro)) }
    $padrao = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"'
    if (-not $SemAtalhos -and -not $script:trocando) { Set-Atalhos }   # numa troca, só no fim: se ela falhar, os antigos servem à versão antiga
    if ($registrar) {
        New-Item -Path $ChaveWindows -Force | Out-Null
        $tirar = "`"$PowerShellExe`" " + ($padrao -f (Join-Path $Raiz 'app\desinstalar.ps1'))
        foreach ($v in @{ DisplayName = $NomeProduto; DisplayVersion = $versoes.produto; Publisher = $NomeProduto; InstallLocation = $Raiz; UninstallString = $tirar; DisplayIcon = "$Raiz\app\icone.ico" }.GetEnumerator()) {
            New-ItemProperty -Path $ChaveWindows -Name $v.Key -Value $v.Value -PropertyType String -Force | Out-Null
        }
        Remove-Item -Path $ChaveGuardado -Recurse -Force -ErrorAction SilentlyContinue
        foreach ($n in 'NoModify', 'NoRepair') { New-ItemProperty -Path $ChaveWindows -Name $n -Value 1 -PropertyType DWord -Force | Out-Null }
    }

    # Tudo que as ferramentas de instalação gravam fica dentro da pasta. Vale só para este processo.
    $casa = Join-Path $Raiz 'casa'
    Get-ChildItem Env: | Where-Object Name -match '^(UV_|npm_|NODE_|PYTHON|PIP_|VIRTUAL_ENV)' | ForEach-Object { Remove-Item "Env:$($_.Name)" }
    $env:TEMP = $env:TMP = Join-Path $casa 'Temp'
    $env:UV_NO_CONFIG = '1'; $env:UV_CACHE_DIR = Join-Path $cache 'uv'; $env:UV_NO_PROGRESS = '1'
    $env:UV_PYTHON_INSTALL_DIR = Join-Path $programas 'python'; $env:UV_PYTHON_PREFERENCE = 'only-managed'
    $env:UV_PYTHON_INSTALL_REGISTRY = '0'; $env:UV_PYTHON_INSTALL_BIN = '0'; $env:UV_HTTP_TIMEOUT = '120'; $env:UV_HTTP_RETRIES = '6'
    if ($Ensaio) { $env:UV_CACHE_DIR = $Ensaio; $env:UV_OFFLINE = '1'; $env:UV_PYTHON_PREFERENCE = 'managed' }
    $env:npm_config_cache = Join-Path $cache 'npm'; $env:npm_config_userconfig = Join-Path $casa '.npmrc'; $env:npm_config_update_notifier = 'false'
    $env:PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = '1'

    # ---- 3 a 7. Programas, todos de código aberto, na versão travada e com o conteúdo conferido
    Step-Etapa (T 'etapa.python')
    Install-Parte 'uv' $versoes.baixar.uv.versao { param($d) Expand-Peca 'uv' $d }
    Install-Parte 'python' "$($versoes.python_webui) $($versoes.python_windows) uv $($versoes.baixar.uv.versao)" { param($d) Invoke-Peca (Join-Path $programas 'uv\uv.exe') @('python', 'install', $versoes.python_webui, $versoes.python_windows) }
    Step-Etapa (T 'etapa.webui')
    Install-Parte 'webui' (Get-Marca 'requisitos-webui.txt' $versoes.python_webui) { param($d) New-Ambiente $d $versoes.python_webui 'requisitos-webui.txt' $versoes.gravados_mb.webui }
    Install-Parte 'documentos' $versoes.documentos.nome {
        param($d)
        foreach ($a in $versoes.documentos.arquivos.PSObject.Properties) {
            Get-Arquivo ($versoes.documentos.url + $a.Name) (Join-Path $d ($versoes.documentos.nome + '\' + $a.Name.Replace('/', '\'))) $a.Value $versoes.documentos.tamanho_mb
        }
    }
    Step-Etapa (T 'etapa.ferramentas')
    Install-Parte 'windows' (Get-Marca 'requisitos-windows.txt' $versoes.python_windows) { param($d) New-Ambiente $d $versoes.python_windows 'requisitos-windows.txt' $versoes.gravados_mb.windows }
    Install-Parte 'node' $versoes.baixar.node.versao { param($d) Expand-Peca 'node' $d 1 }
    Install-Parte 'navegador' (Get-Marca 'navegador\package-lock.json' 'npm') {
        param($d)
        Copy-Item (Join-Path $Raiz 'app\navegador\*.json') $d
        Invoke-Peca (Join-Path $programas 'node\node.exe') @((Join-Path $programas 'node\node_modules\npm\bin\npm-cli.js'), 'ci', '--prefix', $d, '--ignore-scripts', '--no-audit', '--no-fund')
    }
    Step-Etapa (T 'etapa.motor')
    Install-Parte 'ollama' $versoes.baixar.ollama.versao { param($d) Expand-Peca 'ollama' $d }

    # ---- Escolhas iniciais: todas as funções prontas e desligadas
    Step-Etapa (T 'etapa.config')
    $arquivoConfig = Join-Path $Raiz 'dados\config.json'
    $c = Read-Json $arquivoConfig
    if (-not $c) {
        $navegador = Find-Navegador
        $c = [pscustomobject]@{
            idioma = $Idioma; modelo = $Modelo; contexto = (Get-Contexto $maquina); navegador = $(if ($navegador) { $navegador.Nome } else { 'msedge' })
            funcoes = @{ busca = $false; navegador = $false; arquivos = $false; terminal = $false; gmail = $false; drive = $false }
            pasta_trabalho = [Environment]::GetFolderPath('MyDocuments'); pasta_drive = ''
        }
    } else {
        $c.modelo = $Modelo
        Add-Member -InputObject $c -NotePropertyName idioma -NotePropertyValue $Idioma -Force
    }
    if ($Ajudar) { Add-Member -InputObject $c -NotePropertyName ajudar -NotePropertyValue ($Ajudar -eq 'sim') -Force }
    Write-Json $arquivoConfig $c

    Step-Etapa $(if ($baixado) { T 'etapa.modelo_conferir' } elseif ($ficha) { T 'etapa.modelo' $ficha.nome $ficha.gb } else { T 'etapa.modelo_outro' $Modelo })
    $andamento = Join-Path $Raiz 'registro\modelo.json'
    Remove-Item -LiteralPath $andamento -ErrorAction SilentlyContinue
    function Get-Modelo {
        $p = Start-Servicos $Raiz @('baixar-modelo', $andamento)
        while (-not $p.WaitForExit(1000)) {
            $m = Read-Json $andamento
            if ($m) { Show-Andamento ($m.feito / 1MB) ($m.total / 1MB) }
        }
        $p
    }
    $semTroca = ''
    $p = Get-Modelo
    if ($p.ExitCode -and $Atualizar -and $modeloAntes -and $modeloAntes -ne $Modelo) {
        # O modelo novo não veio. A atualização não depende dele: termina com o de antes, e a pessoa fica sabendo.
        Add-Registro "== baixar $Modelo ($($p.ExitCode))`r`n$($p.Erro.Result)"
        $fichaAntes = $modelos | Where-Object id -eq $modeloAntes
        $semTroca = T 'atualizar.sem_troca' $(if ($ficha) { $ficha.nome } else { $Modelo }) $(if ($fichaAntes) { $fichaAntes.nome } else { $modeloAntes }) (Get-Frase $p)
        $c.modelo = $modeloAntes
        Write-Json $arquivoConfig $c
        $p = Get-Modelo
    }
    Assert-Servicos $p

    # Também para quem vem de uma versão que não otimizava. Quem já foi otimizado neste computador passa direto.
    Step-Etapa (T 'etapa.otimizar')
    $comeco = Get-Date
    $p = Start-Servicos $Raiz @('otimizar', '--se-precisar')
    while (-not $p.WaitForExit(1000)) { Show-Andamento ((Get-Date) - $comeco).TotalSeconds 240 -SoBarra }
    $resultado = $p.Saida.Result.Trim()
    if ($p.ExitCode) { Add-Registro $p.Erro.Result }   # não otimizar não impede de usar
    $resultado = @($semTroca, $resultado | Where-Object { $_ }) -join "`n`n"
    if ($resultado) { Write-Host $resultado }

    Step-Etapa (T 'etapa.ligar')
    if ($script:trocando) { Save-Conversas }
    $p = Start-Servicos $Raiz @('iniciar'); $p.WaitForExit()
    Assert-Servicos $p
    # O próprio instalador fica na pasta como uninstall.exe, para a pessoa desinstalar a partir dela.
    $instalador = Join-Path $Raiz 'app\PanglossSetup.exe'
    $gerar = Join-Path (Split-Path $PSScriptRoot) 'empacotador\gerar-instalador.ps1'
    if (-not (Test-Path -LiteralPath $instalador) -and (Test-Path -LiteralPath $gerar)) {
        Invoke-Peca $PowerShellExe @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $gerar, '-Saida', (Join-Path $cache 'instalador'))
        $instalador = Join-Path $cache 'instalador\PanglossSetup.exe'
    }
    if (Test-Path -LiteralPath $instalador) { Move-Item -LiteralPath $instalador -Destination (Join-Path $Raiz 'uninstall.exe') -Force }
    if ($script:trocando) {
        # A nova funcionou: a partir daqui não se volta mais, e a anterior pode sair.
        Remove-Item -LiteralPath $marcaAntes -Force
        $script:trocando = $false
        [void](Remove-Pasta $antes)
        if (-not $SemAtalhos) { Set-Atalhos }
    }
    if (-not (Remove-Pasta $cache)) { Write-Host (T 'instalar.temporarios') }
    if ($registrar) {
        $kb = [int](((Get-ChildItem -LiteralPath $Raiz -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1KB)
        New-ItemProperty -Path $ChaveWindows -Name EstimatedSize -Value $kb -PropertyType DWord -Force | Out-Null
    }
    # O ícone ao lado do relógio, que também se registra para iniciar com o Windows.
    if (-not $SemAtalhos) { Start-Bandeja $Raiz }
    if (-not $Ensaio) { [void](Start-Envio $Raiz) }
    if ($Progresso) { Write-Json $Progresso @{ etapa = $Etapas; etapas = $Etapas; texto = (T 'etapa.pronto'); pronto = $true; geral = 1; resultado = $resultado } }
    Write-Host (T 'instalar.pronto' $Raiz)
    exit 0
} catch {
    # Só as frases escritas para o usuário vão para a tela. O resto fica no registro.
    $falha = $_.Exception
    $temRegistro = $Raiz -and (Test-Path -LiteralPath (Split-Path $registro))
    if ($temRegistro) { Add-Registro ($_ | Out-String) }
    $erro = if ($falha.GetType() -eq [ApplicationException]) { $falha.Message }
        elseif ($falha.GetBaseException().HResult -eq 0x80070070) { T 'erro.disco_cheio' }
        elseif ($temRegistro) { T 'erro.inesperado' $registro }
        else { T 'erro.inesperado_simples' }
    $voltou = $false
    if ($script:trocando) {
        if ($Progresso) { try { Write-Json $Progresso @{ etapa = $script:etapa; etapas = $Etapas; texto = (T 'etapa.desfazer'); geral = 0 } } catch {} }
        try { Undo-Troca; $voltou = $true } catch { Add-Registro ($_ | Out-String) }
        if (-not $SemAtalhos) { try { Start-Bandeja $Raiz } catch {} }
    }
    if ($Progresso) { try { Write-Json $Progresso @{ etapa = $script:etapa; etapas = $Etapas; texto = $script:texto; erro = $erro; voltou = $voltou } } catch {} }
    Write-Host (T 'instalar.erro' $erro)
    exit 1
}
