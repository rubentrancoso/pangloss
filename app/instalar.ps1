# Instala o Pangloss em uma única pasta, sem precisar de administrador.
# Pode ser rodado de novo: continua de onde parou, conserta ou atualiza.
# Exemplo sem janela: powershell -ExecutionPolicy Bypass -File instalar.ps1 -Modelo qwen3.5:4b
param(
    [string]$Pasta = (Join-Path $env:LOCALAPPDATA 'Pangloss'),
    [string]$Modelo,
    [string]$Progresso,      # arquivo que a janela lê para mostrar o andamento
    [string]$Lingua,         # pt, en ou de; sem isto, a da instalação que já existe ou a do Windows
    [string]$Ensaio,         # só para testes: cache do uv já existente; não usa a internet
    [switch]$SemAtalhos
)
. (Join-Path $PSScriptRoot 'comum.ps1')
$ProgressPreference = 'SilentlyContinue'
try { $Raiz = [IO.Path]::GetFullPath($Pasta).TrimEnd('\') } catch { $Raiz = '' }   # caminho que o Windows não aceita: recusado na conferência
Set-Idioma $Lingua $Raiz
$registro = Join-Path "$Raiz\" 'registro\instalacao.log'
$versoes = Read-Json (Join-Path $PSScriptRoot 'versoes.json')
$modelos = Read-Json (Join-Path $PSScriptRoot 'modelos.json')
$programas = Join-Path $Raiz 'programas'
$cache = Join-Path $Raiz 'cache'
$Etapas = 9
$script:etapa = 0
$script:texto = ''
$script:pesos = 20, 20, 100, $versoes.gravados_mb.webui, $versoes.gravados_mb.windows, $versoes.baixar.ollama.tamanho_mb, 20, 4000, 300   # tamanho aproximado de cada etapa, para a barra andar por igual

function Show-Andamento([double]$Feito = 0, [double]$Total = 0) {
    if (-not $Progresso) { return }
    $n = $script:etapa - 1
    # 1.0 e não 1: com número inteiro o PowerShell arredonda a conta e a barra não anda.
    $parte = $(if ($Total) { [math]::Min(1.0, $Feito / $Total) } else { 0.0 })
    $antes = 0.0; for ($i = 0; $i -lt $n; $i++) { $antes += $script:pesos[$i] }
    $geral = ($antes + $parte * $script:pesos[$n]) / ($script:pesos | Measure-Object -Sum).Sum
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
function Install-Parte([string]$Nome, [string]$Versao, [scriptblock]$Como) {
    # Cada peça ganha uma marca quando fica pronta. Sem a marca certa, é refeita do zero.
    $destino = Join-Path $programas $Nome
    $marca = Join-Path $destino '.versao'
    if ((Test-Path -LiteralPath $marca) -and ([IO.File]::ReadAllText($marca) -eq $Versao)) { return }
    if (-not (Remove-Pasta $destino)) { throw (New-Aviso (T 'erro.fechar_programa')) }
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
function Get-Marca([string]$Arquivo, [string]$Extra) { "$Extra " + (Get-FileHash -LiteralPath (Join-Path $Raiz "app\$Arquivo") -Algorithm SHA256).Hash }

try {
    # ---- 1. Conferir antes de tocar em qualquer coisa
    Step-Etapa (T 'etapa.conferir')
    if (-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { throw (New-Aviso (T 'erro.64bits')) }
    if ([Environment]::OSVersion.Version.Build -lt 17763) { throw (New-Aviso (T 'erro.windows')) }
    if ($Raiz.Length -gt 70) { throw (New-Aviso (T 'erro.caminho_longo')) }
    if ($Raiz -match '^\\\\' -or $Raiz.Length -lt 5) { throw (New-Aviso (T 'erro.disco_local')) }
    if ($Raiz -match '\\OneDrive') { throw (New-Aviso (T 'erro.onedrive')) }
    if ((Test-Path -LiteralPath $Raiz) -and -not (Test-Instalacao $Raiz) -and (Get-ChildItem -LiteralPath $Raiz -Force | Select-Object -First 1)) {
        throw (New-Aviso (T 'erro.pasta_ocupada' $Raiz))
    }
    $maquina = Get-Maquina
    if (-not $Modelo) { $Modelo = Get-ModeloSugerido $maquina }
    $ficha = $modelos | Where-Object id -eq $Modelo
    if (-not $ficha -and $Modelo -notmatch '^[\w.\-/]+:[\w.\-]+$') { throw (New-Aviso (T 'erro.modelo' $Modelo)) }
    if ($ficha) { $script:pesos[7] = $ficha.gb * 1000 }
    $novo = -not (Test-Path -LiteralPath (Join-Path $programas 'webui\.versao'))
    $precisa = $(if ($novo) { 14 } else { 3 }) + $(if ($ficha -and -not (Test-Path -LiteralPath (Join-Path $Raiz 'modelos\manifests'))) { $ficha.gb } else { 0 })
    try { $livre = Get-Livre } catch { throw (New-Aviso (T 'erro.disco_local')) }
    if ($livre -lt $precisa) { throw (New-Aviso (T 'erro.espaco' ([math]::Ceiling($precisa)) $livre)) }

    # ---- 2. Pasta, marca, atalhos. A limpeza já funciona a partir daqui, mesmo se a instalação parar no meio.
    Step-Etapa (T 'etapa.pasta')
    Stop-Bandeja $Raiz   # senão ela religaria o que vamos desligar
    if ((Test-Instalacao $Raiz) -and (Test-Path -LiteralPath (Join-Path $Raiz 'dados\processos.json')) -and (Test-Path -LiteralPath (Join-Path $programas 'webui\Scripts\python.exe'))) {
        $p = Start-Servicos $Raiz @('parar'); $p.WaitForExit()
        Assert-Servicos $p
    }
    try { New-Item -ItemType Directory -Force $Raiz | Out-Null }
    catch [UnauthorizedAccessException] { throw (New-Aviso (T 'erro.sem_permissao' $Raiz)) }
    foreach ($d in 'app', 'programas', 'dados', 'modelos', 'registro', 'cache', 'casa\Temp') { New-Item -ItemType Directory -Force (Join-Path $Raiz $d) | Out-Null }
    Write-Json (Join-Path $Raiz '.pangloss') @{ id = 'pangloss'; versao = $versoes.produto }
    if ($PSScriptRoot -ne (Join-Path $Raiz 'app')) {
        if (-not (Remove-Pasta (Join-Path $Raiz 'app'))) { throw (New-Aviso (T 'erro.fechar_programa')) }
        Copy-Item -LiteralPath $PSScriptRoot -Destination (Join-Path $Raiz 'app') -Recurse
    }
    # O .exe já traz o ícone ao lado do relógio pronto; pela pasta do projeto (Instalar.cmd) ele é compilado agora.
    $bandeja = Join-Path $Raiz 'app\Pangloss.exe'
    $compilar = Join-Path (Split-Path $PSScriptRoot) 'empacotador\compilar-bandeja.ps1'
    if (-not (Test-Path -LiteralPath $bandeja) -and (Test-Path -LiteralPath $compilar)) { Invoke-Peca $PowerShellExe @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $compilar, '-Saida', $bandeja) }
    if (-not (Test-Path -LiteralPath $bandeja)) { Add-Registro "Falta $bandeja"; throw (New-Aviso (T 'erro.peca' $registro)) }
    if (-not $SemAtalhos) {
        $padrao = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"'
        $shell = New-Object -ComObject WScript.Shell
        Remove-Atalhos $Raiz   # os de antes, que podem ter o nome em outra língua
        foreach ($a in Get-Atalhos) {
            # Se já houver um atalho do usuário com este nome, que não seja nosso, ele fica como está.
            if ((Test-Path -LiteralPath $a) -and $shell.CreateShortcut($a).Arguments -notmatch 'app\\painel\.ps1') { continue }
            $s = $shell.CreateShortcut($a)
            $s.TargetPath = $PowerShellExe; $s.Arguments = $padrao -f (Join-Path $Raiz 'app\painel.ps1')
            $s.WorkingDirectory = $env:SystemRoot; $s.WindowStyle = 7; $s.Description = T 'instalar.atalho'
            $s.IconLocation = "$Raiz\app\icone.ico,0"
            $s.Save()
        }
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
    Write-Json $arquivoConfig $c

    Step-Etapa $(if ($ficha) { T 'etapa.modelo' $ficha.nome $ficha.gb } else { T 'etapa.modelo_outro' $Modelo })
    $andamento = Join-Path $Raiz 'registro\modelo.json'
    $p = Start-Servicos $Raiz @('baixar-modelo', $andamento)
    while (-not $p.WaitForExit(1000)) {
        $m = Read-Json $andamento
        if ($m) { Show-Andamento ($m.feito / 1MB) ($m.total / 1MB) }
    }
    Assert-Servicos $p

    Step-Etapa (T 'etapa.ligar')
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
    if (-not (Remove-Pasta $cache)) { Write-Host (T 'instalar.temporarios') }
    if (-not $SemAtalhos) {
        $kb = [int](((Get-ChildItem -LiteralPath $Raiz -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1KB)
        New-ItemProperty -Path $ChaveWindows -Name EstimatedSize -Value $kb -PropertyType DWord -Force | Out-Null
    }
    # O ícone ao lado do relógio, que também se registra para iniciar com o Windows.
    if (-not $SemAtalhos) { Start-Bandeja $Raiz }
    if ($Progresso) { Write-Json $Progresso @{ etapa = $Etapas; etapas = $Etapas; texto = (T 'etapa.pronto'); pronto = $true } }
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
    if ($Progresso) { try { Write-Json $Progresso @{ etapa = $script:etapa; etapas = $Etapas; texto = $script:texto; erro = $erro } } catch {} }
    Write-Host (T 'instalar.erro' $erro)
    exit 1
}
