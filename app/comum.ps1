# Funções usadas pelo instalador, pelo painel e pela limpeza. Compatível com o PowerShell que já vem no Windows.
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}   # sem console não há o que ajustar
$ChaveWindows = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Pangloss'
$ChaveGuardado = 'HKCU:\Software\Pangloss'   # depois de desinstalar guardando: onde ficaram as configurações
$ChaveInicio = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$Contato = 'https://www.linkedin.com/in/rubentrancoso'   # link "Entrar em contato com o desenvolvedor"
$EmailContato = 'rubentrancoso@gmail.com'   # para onde vai o diagnóstico, quando a pessoa decide enviar
$PowerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

function Initialize-Janelas {
    # O atalho abre o PowerShell escondido, e o Windows aplica esse "escondido" à primeira janela do programa.
    # Esta janela vazia gasta o efeito, para que as de verdade apareçam.
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    # Sem isto, a barra de tarefas mostra a janela como "Windows PowerShell", com o ícone dele.
    try { [void](Add-Type -Name Barra -Namespace Pangloss -PassThru -MemberDefinition '[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);')::SetCurrentProcessExplicitAppUserModelID($(if ($Instalador) { 'Pangloss.Instalador' } else { 'Pangloss' })) } catch {}
    [Windows.Forms.Application]::EnableVisualStyles()
    $vazia = New-Object Windows.Forms.Form -Property @{ ShowInTaskbar = $false; Opacity = 0; FormBorderStyle = 'None' }
    $vazia.Show(); $vazia.Close()
}

function Test-Instalacao([string]$Raiz) {
    # Só mexemos em pastas com a nossa marca. Nunca em uma pasta qualquer do usuário.
    try { return (Get-Content -LiteralPath (Join-Path $Raiz '.pangloss') -Raw -Encoding UTF8 | ConvertFrom-Json).id -eq 'pangloss' }
    catch { return $false }
}

function Remove-Pasta([string]$Caminho) {
    # rd não entra em atalhos de pasta: o que eles apontam fora daqui fica intacto.
    if (-not [IO.Path]::IsPathRooted($Caminho) -or $Caminho.TrimEnd('\').Length -lt 5) { throw "Caminho recusado: $Caminho" }
    for ($i = 0; $i -lt 8 -and (Test-Path -LiteralPath $Caminho); $i++) {
        if ($i) { Start-Sleep -Seconds 2 }
        Start-Process -FilePath "$env:SystemRoot\System32\cmd.exe" -ArgumentList "/d /s /c `"rd /s /q `"\\?\$($Caminho.TrimEnd('\'))`"`"" -WindowStyle Hidden -Wait
    }
    return -not (Test-Path -LiteralPath $Caminho)
}

function ConvertTo-Argumentos([string[]]$Lista) {
    ($Lista | ForEach-Object { if ($_ -match '[\s"]' -or $_ -eq '') { '"' + ($_ -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"' } else { $_ } }) -join ' '
}

function Start-Oculto([string]$Programa, [string[]]$Lista, [string]$Pasta) {
    # Sem janela preta. A saída fica guardada no objeto para mostrar o erro ao usuário.
    $i = New-Object Diagnostics.ProcessStartInfo $Programa, (ConvertTo-Argumentos $Lista)
    $i.UseShellExecute = $false; $i.CreateNoWindow = $true
    $i.RedirectStandardError = $true; $i.RedirectStandardOutput = $true
    $i.StandardErrorEncoding = $i.StandardOutputEncoding = New-Object Text.UTF8Encoding $false
    if ($Pasta) { $i.WorkingDirectory = $Pasta }
    $p = [Diagnostics.Process]::Start($i)
    Add-Member -InputObject $p -NotePropertyName Saida -NotePropertyValue $p.StandardOutput.ReadToEndAsync()
    Add-Member -InputObject $p -NotePropertyName Erro -NotePropertyValue $p.StandardError.ReadToEndAsync()
    return $p
}

function Start-Servicos([string]$Raiz, [string[]]$Lista) {
    Start-Oculto (Join-Path $Raiz 'programas\webui\Scripts\python.exe') (@('-I', (Join-Path $Raiz 'app\servicos.py')) + $Lista) $Raiz
}

function Get-Frase($P) {
    # O que mostrar quando servicos.py falha: a frase pronta dele, nunca texto técnico.
    $frase = $P.Erro.Result.Trim()
    if (-not $frase -or $frase -match 'Traceback') { $frase = T 'erro.inesperado_simples' }
    $frase
}

function Start-Painel([string]$Raiz) {
    Start-Process $PowerShellExe "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Raiz\app\painel.ps1`"" -WorkingDirectory $env:SystemRoot -WindowStyle Hidden
}

# O ícone ao lado do relógio. O nome é o mesmo montado em Bandeja.cs, um para cada pasta de instalação.
function Start-Envio([string]$Raiz) {
    # Só com a permissão da pessoa. Roda escondido e à parte: nada aqui espera por ele nem falha por causa dele.
    if (-not (Read-Json (Join-Path $Raiz 'dados\config.json')).ajudar) { return $false }
    try { Start-Process $PowerShellExe "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Raiz\app\enviar.ps1`"" -WorkingDirectory $env:SystemRoot -WindowStyle Hidden; $true } catch { $false }
}

function Show-Ajudar($Dono) { [void](Show-Caixa (T 'ajudar.explica') -Dono $Dono) }   # o que é enviado, para onde e o que nunca vai

function Get-NomeBandeja([string]$Raiz) { 'Pangloss ' + $Raiz.TrimEnd('\').ToLowerInvariant().Replace('\', '/') }
function Start-Bandeja([string]$Raiz) {
    $exe = Join-Path $Raiz 'app\Pangloss.exe'
    if (Test-Path -LiteralPath $exe) { Start-Process $exe '--icone' -WorkingDirectory $env:SystemRoot }   # se já houver um aberto, o segundo sai sozinho
}
function Stop-Bandeja([string]$Raiz) {
    # Pede para sair (assim o ícone some na hora) e espera. O que sobrar o chamador encerra pela pasta.
    $aviso = $null
    if ([Threading.EventWaitHandle]::TryOpenExisting((Get-NomeBandeja $Raiz) + ' fechar', [ref]$aviso)) { [void]$aviso.Set(); $aviso.Dispose() }
    $exe = Join-Path $Raiz 'app\Pangloss.exe'
    $vigia = Join-Path $Raiz 'app\servicos.py'
    for ($i = 0; $i -lt 20; $i++) {
        $restam = @(Get-CimInstance Win32_Process -Filter "Name='Pangloss.exe' OR Name='python.exe'" | Where-Object {
            $_.ExecutablePath -eq $exe -or ($_.CommandLine -like '*vigiar' -and $_.CommandLine.IndexOf($vigia, [StringComparison]::OrdinalIgnoreCase) -ge 0) })
        if (-not $restam) { return }
        if ($i -ge 6) { $restam | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue } }
        Start-Sleep -Milliseconds 500
    }
}
function Get-InicioDaPasta([string]$Raiz) {
    # Nomes dos registros "iniciar com o Windows" que abrem esta instalação.
    $k = Get-Item -Path $ChaveInicio -ErrorAction SilentlyContinue
    if ($k) { $k.GetValueNames() | Where-Object { "$($k.GetValue($_))".IndexOf("`"$($Raiz.TrimEnd('\'))\app\", [StringComparison]::OrdinalIgnoreCase) -ge 0 } }
}

function Write-Json([string]$Caminho, $Valor) {
    $tmp = "$Caminho.tmp"
    [IO.File]::WriteAllText($tmp, (ConvertTo-Json $Valor -Depth 8), (New-Object Text.UTF8Encoding $false))
    # Se outra parte do programa estiver lendo o arquivo neste instante, o Windows recusa a troca: espera e repete.
    for ($i = 0; ; $i++) {
        try { Move-Item -LiteralPath $tmp -Destination $Caminho -Force -ErrorAction Stop; return }
        catch { if ($i -ge 19) { throw }; Start-Sleep -Milliseconds 50 }
    }
}

function Read-Json([string]$Caminho) {
    # Lê sem trancar o arquivo para quem estiver gravando.
    try {
        $f = [IO.File]::Open($Caminho, 'Open', 'Read', 'ReadWrite, Delete')
        try { (New-Object IO.StreamReader $f).ReadToEnd() | ConvertFrom-Json } finally { $f.Dispose() }
    } catch { $null }
}
$Comunidade = (Read-Json (Join-Path $PSScriptRoot 'versoes.json')).comunidade   # convites da instalação e do desempenho; o ícone e a conversa leem o mesmo lugar

function Get-Maquina {
    $ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    $video, $nomes = 0, @()
    Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue | ForEach-Object {
        $v = $_.'HardwareInformation.qwMemorySize'
        if ($v -is [long] -or $v -is [uint64]) { $video = [math]::Max($video, [math]::Round($v / 1GB)) }
        if ($_.DriverDesc -match 'NVIDIA|AMD|Radeon|Intel|Qualcomm|Adreno' -and $nomes -cnotcontains $_.DriverDesc) { $nomes += $_.DriverDesc }
    }
    # A mesma assinatura do otimizar.py: diz se uma medição guardada é deste computador, como ele está hoje.
    [array]::Sort($nomes, [StringComparer]::Ordinal)
    [pscustomobject]@{ Ram = $ram; Video = $video; Assinatura = ($nomes -join ' + ') + " | $ram GB" }
}

# ---- Velocidade esperada de cada modelo
# Para cada pedaço de palavra o computador lê o modelo inteiro ("por_vez": os que leem só uma parte). Então a velocidade
# é quantos GB por segundo ele lê, dividido pelo tamanho. O Otimizar já mediu um modelo aqui: dele se tira a dos outros.
$Fluente = 15   # tokens por segundo; o mesmo RAPIDO do otimizar.py
function Get-Peso($Modelo) { if ($Modelo.por_vez) { [double]$Modelo.por_vez } else { [double]$Modelo.gb } }
function Test-NaPlaca($Modelo, $Video) { $Modelo.gb * 1.15 -le $Video }   # inteiro na placa, com espaço para a conversa
function Test-Cabe($Modelo, $Maquina) {
    # Na memória do computador ou, com uma placa grande, quase todo nela: aí basta o computador ter 16 GB.
    $Maquina.Ram + 1 -ge $Modelo.ram -or ($Maquina.Ram + 1 -ge 16 -and $Modelo.gb -and (Test-NaPlaca $Modelo $Maquina.Video))
}
function Get-Ritmo($Config, $Maquina, $Modelos) {
    $r = [pscustomobject]@{ Medidos = @{}; Placa = 0.0; Contas = 0.0 }
    $dividido = 0.0
    if ($Config.otimizado) {
        foreach ($p in $Config.otimizado.PSObject.Properties) {
            $o = $p.Value
            if (-not $o.resposta -or $o.assinatura -cne $Maquina.Assinatura) { continue }
            $r.Medidos[$p.Name] = [double]$o.resposta
            $m = $Modelos | Where-Object id -eq $p.Name
            # Medido na bateria, com calor ou com a placa ocupada: vale para ele, mas não serve de base para os outros.
            if (-not $m -or @($o.avisos | Where-Object { $_.texto -match 'bateria|economia|calor|ocupada|memoria|lenta' })) { continue }
            $gbs = (Get-Peso $m) * $o.resposta
            if ($o.parte -ge 99) { $r.Placa = [math]::Max($r.Placa, $gbs) }
            elseif ($o.parte -lt 3) { $r.Contas = [math]::Max($r.Contas, $gbs) }
            else { $dividido = [math]::Max($dividido, $gbs * ($o.parte / 700 + 1 - $o.parte / 100)) }   # dividido: conta a placa como 7 vezes o processador
        }
    }
    if (-not $r.Contas) { $r.Contas = if ($dividido) { $dividido } elseif ($r.Placa) { [math]::Min(40.0, $r.Placa) } else { 0 } }
    if (-not $r.Placa -and $dividido) { $r.Placa = 7 * $dividido }
    $r
}
function Get-Velocidade($Modelo, $Maquina, $Ritmo) {
    # Tokens por segundo: medidos, ou estimados a partir do que foi medido. Vazio se não há de onde tirar.
    if (-not $Ritmo) { return }
    if ($Ritmo.Medidos.ContainsKey($Modelo.id)) { return [pscustomobject]@{ Valor = $Ritmo.Medidos[$Modelo.id]; Medida = $true } }
    if (-not $Ritmo.Contas -or -not $Modelo.ram -or -not (Test-Cabe $Modelo $Maquina)) { return }
    $na = if ($Ritmo.Placa) { [math]::Min(1.0, [math]::Max(0, $Maquina.Video - 1.5) / ($Modelo.gb * 1.2 + 0.8)) } else { 0 }   # a conversa também ocupa a placa, e o Windows fica com uma parte
    $segundos = (Get-Peso $Modelo) * ($(if ($na) { $na / $Ritmo.Placa } else { 0 }) + (1 - $na) / $Ritmo.Contas)
    [pscustomobject]@{ Valor = 1 / $segundos; Medida = $false }
}
function Format-Velocidade($Velocidade) {
    if (-not $Velocidade) { return '' }
    $v = $Velocidade.Valor
    if ($Velocidade.Medida) { return T 'lista.tokens' $(if ($v -ge 10) { $v.ToString('0', $Cultura) } else { $v.ToString('0.0', $Cultura) }) }
    # Estimativa não tem precisão para mostrar unidades: 74 vira ~75.
    '~' + (T 'lista.tokens' $(if ($v -ge 20) { 5 * [math]::Round($v / 5) } else { [math]::Max(1.0, [math]::Round($v)) }))
}
function Add-ModeloAtual($Modelos, [string]$Id) {
    # Quem usa um modelo que não está na nossa lista continua vendo o dele nela.
    if ($Id -and @($Modelos.id) -notcontains $Id) { [pscustomobject]@{ id = $Id; nome = $Id; gb = $null; ram = 0; bits = $null; para = $null } }
    $Modelos
}
function Test-Baixado([string]$Raiz, [string]$Id) {
    $nome, $tag = $Id -split ':', 2
    if ($nome -notmatch '/') { $nome = "library/$nome" }
    [IO.File]::Exists("$($Raiz.TrimEnd('\'))\modelos\manifests\registry.ollama.ai\$($nome.Replace('/', '\'))\$tag")   # a pasta pode estar pela metade, enquanto a pessoa digita
}
function Get-Sinal([bool]$Baixado) { if ($Baixado) { [string][char]0x2713 } else { [string][char]0x2601 } }   # o mesmo do filtro: já está aqui, ou ainda na nuvem

function Get-ModeloSugerido($Maquina, $Ritmo, $Modelos) {
    if ($Ritmo.Contas) {
        # Já medido: o mais capaz que cabe na memória e ainda responde com folga.
        foreach ($id in 'qwen3.8:27b', 'qwen4:35b-a3b', 'qwen3.5:9b', 'qwen3.5:4b') {
            $m = $Modelos | Where-Object id -eq $id
            if (-not (Test-Cabe $m $Maquina) -or ($id -eq 'qwen4:35b-a3b' -and $Maquina.Ram -lt 60)) { continue }
            if ((Get-Velocidade $m $Maquina $Ritmo).Valor -ge $Fluente) { return $id }
        }
        return 'qwen3.5:2b'
    }
    if ($Maquina.Video -ge 20) { 'qwen3.8:27b' }
    elseif ($Maquina.Ram -ge 60) { 'qwen4:35b-a3b' }
    elseif ($Maquina.Video -ge 8 -and $Maquina.Ram -ge 15) { 'qwen3.5:9b' }
    elseif ($Maquina.Ram -ge 11) { 'qwen3.5:4b' }
    else { 'qwen3.5:2b' }
}

function Get-Quantizado($Modelo) {
    if ($Modelo.bits -ge 16) { T 'quant.nao' } else { T 'quant.sim' $Modelo.bits }
}

function Get-Situacao($Modelo, $Maquina, $Sugerido, $Velocidade) {
    # Como o modelo fica neste computador: pela velocidade, se já houve medição aqui; senão, só pelo tamanho.
    # Quem lê até 4,5 GB por vez anda bem mesmo sem caber na placa. "basico": pequeno demais para recomendar.
    # "original": modificado por terceiros (abliterado); é escolha da pessoa, nunca recomendação nossa.
    if ($Modelo.id -eq $Sugerido.id) { return 'melhor' }
    if (-not (Test-Cabe $Modelo $Maquina)) { return 'memoria' }
    if (-not $Modelo.gb) { return 'fora' }   # não é da nossa lista: nada a dizer sobre ele
    if ($Velocidade) { if ($Velocidade.Valor -lt $Fluente) { return 'lento' } }
    elseif (-not ((Get-Peso $Modelo) -le 4.5 -or $Modelo.gb + 1 -le $Maquina.Video)) { return 'lento' }
    if (-not $Modelo.basico -and -not $Modelo.original -and $Modelo.gb -ge $Sugerido.gb / 3) { 'recomendado' } else { 'bem' }
}

# ---- Filtros da lista: quanta memória e que placa de vídeo a pessoa quer considerar
# Cada caixa guarda no Tag o valor de cada linha: -1 é o deste computador, 0 é qualquer um.
function Show-Filtros($Memoria, $Placa, $Onde, $Maquina, $Dica) {
    # Escreve as opções na língua atual, sem mudar o que estava escolhido.
    $daqui = @{ ram = $(if ($Maquina.Ram + 1 -ge 8) { -1 }); placa = $(if ($Maquina.Video -ge 2) { -1 }) }   # com menos que isso, a lista ficaria vazia
    $valores = @{ ram = @($daqui.ram, 0, 8, 16, 24, 32, 48, 64, 96, 128, 192, 256); placa = @(0, $daqui.placa, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96) }
    foreach ($p in @($Memoria, 'ram', $Maquina.Ram), @($Placa, 'placa', $Maquina.Video)) {
        $caixa, $nome, $meu = $p
        $qual = [math]::Max(0, $caixa.SelectedIndex)
        $caixa.Tag = [int[]]@($valores.$nome | Where-Object { $null -ne $_ })
        $caixa.Items.Clear()
        foreach ($v in $caixa.Tag) { [void]$caixa.Items.Add($(switch ($v) { -1 { T "filtro.$nome.daqui" $meu } 0 { T "filtro.$nome.qualquer" } default { T "filtro.$nome" $v } })) }
        $caixa.SelectedIndex = $qual
    }
    # Onde o modelo está. A posição é o valor: 0 tanto faz, 1 já baixado, 2 ainda na nuvem.
    $qual = [math]::Max(0, $Onde.SelectedIndex)
    $Onde.Items.Clear()
    $Onde.Items.AddRange(@((T 'filtro.onde.qualquer'), "$(Get-Sinal $true) $(T 'filtro.onde.aqui')", "$(Get-Sinal $false) $(T 'filtro.onde.nuvem')"))
    $Onde.SelectedIndex = $qual
    $Dica.SetToolTip($Placa, (T 'filtro.placa.sobre')); $Dica.SetToolTip($Onde, (T 'filtro.onde.sobre'))
}
function New-BotaoLivres($Botao, $Dica) {
    # Um filtro que fica apertado: ligado, a lista mostra só os abliterados.
    $Botao.Appearance = 'Button'; $Botao.FlatStyle = 'Flat'; $Botao.TextAlign = 'MiddleCenter'
    $Botao.FlatAppearance.BorderColor = 'Silver'; $Botao.FlatAppearance.CheckedBackColor = [Drawing.Color]::FromArgb(204, 228, 247)
    $Botao.Text = T 'filtro.livres'; $Dica.SetToolTip($Botao, (T 'filtro.livres.sobre'))
}
function Select-Modelos($Modelos, $Maquina, [int]$Memoria, [int]$Placa, [string[]]$Fica, [bool]$Livres, [int]$Onde, [string]$Raiz) {
    # Com uma placa escolhida, só os que cabem inteiros nela. $Livres: só os abliterados, em vez dos originais. $Onde: 1 só os já baixados em $Raiz, 2 só os outros. O modelo em uso ($Fica) aparece sempre.
    $video = if ($Placa -lt 0) { $Maquina.Video } else { $Placa }
    $pc = [pscustomobject]@{ Ram = $(if ($Memoria -lt 0) { $Maquina.Ram } else { $Memoria }); Video = $(if ($Placa) { $video } elseif ($Memoria -lt 0) { $Maquina.Video } else { 0 }) }
    $Modelos | Where-Object { $_.id -in $Fica -or ([bool]$_.original -eq $Livres -and (-not $Onde -or (Test-Baixado $Raiz $_.id) -eq ($Onde -eq 1)) -and (-not $Memoria -or (Test-Cabe $_ $pc)) -and (-not $Placa -or (Test-NaPlaca $_ $video))) }
}

function Get-Contexto($Maquina) {
    # Com todas as funções ligadas, só as instruções ocupam uns 6 mil: menos de 16 mil não deixa espaço para a conversa.
    if ($Maquina.Ram -ge 30) { 32768 } else { 16384 }
}

function Find-Navegador {
    # O Edge vem no Windows, mas pode ter sido removido; o Chrome serve igual.
    foreach ($n in @(@('msedge', 'Microsoft\Edge\Application\msedge.exe'), @('chrome', 'Google\Chrome\Application\chrome.exe'))) {
        foreach ($b in ${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA) {
            if ($b -and (Test-Path -LiteralPath (Join-Path $b $n[1]))) { return [pscustomobject]@{ Nome = $n[0]; Caminho = (Join-Path $b $n[1]) } }
        }
    }
}

function Get-NavegadorConversa([string]$Raiz) {
    # O navegador aberto com o perfil desta instalação. O do dia a dia da pessoa, e o que a IA usa, ficam de fora.
    $perfil = "$($Raiz.TrimEnd('\'))\dados\janela"   # Join-Path falha se a unidade não existe
    Get-CimInstance Win32_Process -Filter "Name='msedge.exe' OR Name='chrome.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine -notmatch ' --type=' -and $_.CommandLine -match ([regex]::Escape($perfil) + '["\\\s]*(\s|$)') } |
        ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue }
}
function Show-Conversa([string]$Raiz) {
    # Já há uma conversa aberta? Traz para a frente, em vez de abrir outra.
    $aberta = Get-NavegadorConversa $Raiz | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
    if (-not $aberta) { return $false }
    $janela = Add-Type -Name Frente -Namespace Pangloss -PassThru -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr janela);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr janela, int como);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr janela);
'@
    if ($janela::IsIconic($aberta.MainWindowHandle)) { [void]$janela::ShowWindow($aberta.MainWindowHandle, 9) }
    [void]$janela::SetForegroundWindow($aberta.MainWindowHandle)
    $true
}
function Close-Conversa([string]$Raiz) {
    # Pede para fechar, como no X de cada janela. O que não fechar em alguns segundos é encerrado.
    for ($i = 0; $i -lt 20; $i++) {
        $abertas = @(Get-NavegadorConversa $Raiz)
        if (-not $abertas) { return }
        $abertas | ForEach-Object { [void]$_.CloseMainWindow() }
        Start-Sleep -Milliseconds 250
    }
    Get-NavegadorConversa $Raiz | Stop-Process -Force -ErrorAction SilentlyContinue
}

function Open-Conversa([string]$Raiz) {
    $c = Read-Json (Join-Path $Raiz 'dados\config.json')
    $url = "http://127.0.0.1:$($c.portas.webui)/?lng=$Cultura"
    # O ícone ao lado do relógio põe o nome e o ícone do Pangloss na janela que vai abrir e procura versão nova.
    $aviso = $null
    if ([Threading.EventWaitHandle]::TryOpenExisting((Get-NomeBandeja $Raiz) + ' conversa', [ref]$aviso)) { [void]$aviso.Set(); $aviso.Dispose() }
    if (Show-Conversa $Raiz) { return }
    $n = Find-Navegador
    if (-not $n) { Start-Process $url; return }
    # Janela própria, com histórico e login guardados dentro da instalação: a limpeza leva tudo junto.
    # O navegador também deixa arquivos na pasta temporária: que seja a nossa.
    $antes = $env:TEMP, $env:TMP
    $env:TEMP = $env:TMP = (New-Item -ItemType Directory -Force (Join-Path $Raiz 'dados\temp-janela')).FullName
    try {
        Start-Process -FilePath $n.Caminho -ArgumentList (ConvertTo-Argumentos @("--app=$url", "--user-data-dir=$(Join-Path $Raiz 'dados\janela')", '--no-first-run', '--no-default-browser-check', '--disable-sync', '--disable-background-mode'))
    } finally { $env:TEMP, $env:TMP = $antes }
}

function Get-ProcessosDaPasta([string]$Raiz) {
    # Programas que moram na instalação, as janelas de navegador com perfil dentro dela, o painel, o diagnóstico e o desempenho.
    $dentro = $Raiz.TrimEnd('\') + '\'
    $janelas = [regex]::Escape($dentro + 'app\') + '(painel|abrir|diagnostico|desempenho)\.ps1'
    Get-CimInstance Win32_Process | Where-Object {
        ($_.ExecutablePath -and $_.ExecutablePath.StartsWith($dentro, 'OrdinalIgnoreCase')) -or
        ($_.Name -in 'msedge.exe', 'chrome.exe' -and $_.CommandLine -and $_.CommandLine.IndexOf($dentro, [StringComparison]::OrdinalIgnoreCase) -ge 0) -or
        ($_.Name -eq 'powershell.exe' -and $_.CommandLine -match $janelas)
    }
}

function Test-Instalando([string]$Raiz) {
    # Há um instalador trabalhando nesta pasta agora?
    $alvo = '\\instalar\.ps1"?\s.*-Pasta\s+"?' + [regex]::Escape($Raiz.TrimEnd('\')) + '\\*"?(\s|$)'
    [bool](Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match $alvo })
}

$Textos = Read-Json (Join-Path $PSScriptRoot 'textos.json')
if (-not $Textos) { throw 'textos.json' }
$Linguas = [ordered]@{ pt = 'Português'; en = 'English'; de = 'Deutsch' }

function Set-Idioma([string]$Qual, [string]$Raiz) {
    # Vale a língua pedida; sem ela, a guardada na instalação; sem ela, a do Windows.
    if (-not $Linguas.Contains($Qual) -and $Raiz) { $Qual = (Read-Json (Join-Path $Raiz 'dados\config.json')).idioma }
    if (-not $Linguas.Contains($Qual)) { $Qual = (Get-UICulture).TwoLetterISOLanguageName }
    if (-not $Linguas.Contains($Qual)) { $Qual = 'en' }
    $script:Idioma = $Qual
    $script:Cultura = [Globalization.CultureInfo]::GetCultureInfo(@{ pt = 'pt-BR'; en = 'en-US'; de = 'de-DE' }[$Qual])
    $script:NomeProduto = $Textos.produto.$Qual
}

function T([string]$Chave) {
    # O texto na língua atual. {0}, {1} recebem os valores que vierem depois da chave.
    $texto = $Textos.$Chave.$Idioma
    if (-not $texto) { throw "textos.json: $Chave ($Idioma)" }
    [string]::Format($Cultura, $texto, [object[]]$args)
}

function New-Aviso([string]$Texto) {
    # Erro com texto pronto para a tela. Os outros erros são técnicos e só vão para o registro.
    New-Object ApplicationException $Texto
}

function Get-Icone {
    # Fica na memória: o desinstalador ainda mostra um aviso depois de apagar a pasta do programa.
    if (-not $script:Icone) { $script:Icone = New-Object Drawing.Icon (Join-Path $PSScriptRoot $(if ($Instalador) { 'instalador.ico' } else { 'icone.ico' })) }
    $script:Icone
}

function Show-Caixa([string]$Texto, [string[]]$Botoes = @((T 'botao.ok')), [int]$Padrao = 0, [string]$Titulo = $NomeProduto, $Dono, [switch]$Aviso) {
    # Pergunta com botões na língua do programa (os da caixa comum seguem a língua do Windows).
    # Devolve o número do botão clicado; fechar a caixa vale como o último botão.
    $d = New-Object Windows.Forms.Form -Property @{ Text = $Titulo; StartPosition = $(if ($Dono) { 'CenterParent' } else { 'CenterScreen' }); FormBorderStyle = 'FixedDialog'; MaximizeBox = $false; MinimizeBox = $false; ShowInTaskbar = -not $Dono; Font = (New-Object Drawing.Font 'Segoe UI', 10); BackColor = 'White'; Icon = (Get-Icone) }
    $figura = New-Object Windows.Forms.PictureBox -Property @{ Location = '20,20'; Size = '32,32'; Image = $(if ($Aviso) { [Drawing.SystemIcons]::Warning } else { [Drawing.SystemIcons]::Information }).ToBitmap() }
    $letras = New-Object Windows.Forms.Label -Property @{ Location = '66,20'; AutoSize = $true; MaximumSize = '430,0'; Text = $Texto }
    $d.Controls.AddRange(@($figura, $letras))
    $y = [math]::Max(60, $letras.PreferredHeight + 28) + 14
    $b = @(for ($i = 0; $i -lt $Botoes.Count; $i++) {
        $largura = [math]::Max(96, [Windows.Forms.TextRenderer]::MeasureText($Botoes[$i], $d.Font).Width + 28)
        New-Object Windows.Forms.Button -Property @{ Text = $Botoes[$i]; Tag = $i; Size = "$largura,34"; TabIndex = $i }
    })
    $soma = ($b | Measure-Object Width -Sum).Sum + 8 * ($b.Count - 1)
    $d.ClientSize = New-Object Drawing.Size ([math]::Max(520, $soma + 40)), ($y + 50)
    $x = $d.ClientSize.Width - 20 - $soma
    $d.Tag = $Botoes.Count - 1
    foreach ($um in $b) {
        $um.Location = New-Object Drawing.Point $x, $y
        $x += $um.Width + 8
        $um.Add_Click({ $janela = $this.FindForm(); $janela.Tag = $this.Tag; $janela.Close() })
        $d.Controls.Add($um)
    }
    $d.CancelButton = $b[-1]
    $d.ActiveControl = $b[$Padrao]
    if ($Dono) { [void]$d.ShowDialog($Dono) } else { $d.TopMost = $true; [void]$d.ShowDialog() }
    $escolha = [int]$d.Tag
    $d.Dispose()
    return $escolha
}

function Show-PerguntaApagar([string]$Raiz) {
    # Devolve 'guardar', 'tudo' ou vazio (desistiu).
    $soGuardado = -not (Test-Path -LiteralPath (Join-Path $Raiz 'app'))
    $d = New-Object Windows.Forms.Form -Property @{ Text = (T 'apagar.titulo'); ClientSize = '520,290'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedDialog'; MaximizeBox = $false; MinimizeBox = $false; Font = (New-Object Drawing.Font 'Segoe UI', 10); BackColor = 'White'; Icon = (Get-Icone) }
    $texto = New-Object Windows.Forms.Label -Property @{ Location = '20,16'; Size = '480,132' }
    $caixa = New-Object Windows.Forms.CheckBox -Property @{ Location = '20,152'; Size = '480,66'; Text = (T 'apagar.opcao') }
    $sim = New-Object Windows.Forms.Button -Property @{ Location = '360,238'; Size = '140,34'; Text = (T 'janela.desinstalar'); DialogResult = 'OK' }
    $nao = New-Object Windows.Forms.Button -Property @{ Location = '242,238'; Size = '110,34'; Text = (T 'botao.cancelar'); DialogResult = 'Cancel' }
    $escrever = { $texto.Text = $(if ($caixa.Checked) { T 'apagar.tudo' $Raiz } else { T 'apagar.guardar' $Raiz }) }
    $caixa.Add_CheckedChanged($escrever)
    if ($soGuardado) { $caixa.Checked = $true; $caixa.Enabled = $false }
    & $escrever
    $d.Controls.AddRange(@($texto, $caixa, $sim, $nao))
    $d.AcceptButton = $d.CancelButton = $nao
    if ($d.ShowDialog() -eq 'OK') { if ($caixa.Checked) { 'tudo' } else { 'guardar' } }
}

function Get-Atalhos([switch]$TodasAsLinguas) {
    $nomes = if ($TodasAsLinguas) { $Linguas.Keys | ForEach-Object { $Textos.produto.$_ } | Select-Object -Unique } else { $NomeProduto }
    foreach ($p in 'Desktop', 'Programs') { foreach ($n in $nomes) { Join-Path ([Environment]::GetFolderPath($p)) "$n.lnk" } }
}

function Get-AtalhosDaPasta([string]$Raiz) {
    # Só os que abrem esta instalação: um atalho com o mesmo nome feito pelo usuário fica.
    $s = New-Object -ComObject WScript.Shell
    $dentro = "`"$($Raiz.TrimEnd('\'))\"
    foreach ($a in Get-Atalhos -TodasAsLinguas) {
        if (-not (Test-Path -LiteralPath $a)) { continue }
        $l = $s.CreateShortcut($a)   # até a 0.3.0 o atalho abria o PowerShell com a pasta no argumento
        if ("`"$($l.TargetPath)`" $($l.Arguments)".IndexOf($dentro, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $a }
    }
}
function Remove-Atalhos([string]$Raiz) { Get-AtalhosDaPasta $Raiz | ForEach-Object { Remove-Item -LiteralPath $_ -Force } }

Set-Idioma
