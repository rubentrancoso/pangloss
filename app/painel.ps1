# Painel do Pangloss: escolher as funções (na primeira vez, antes de a conversa abrir), ligar e desligar o programa e cada função, trocar o modelo e desinstalar.
. (Join-Path $PSScriptRoot 'comum.ps1')
Initialize-Janelas
$Raiz = Split-Path $PSScriptRoot
Set-Idioma '' $Raiz
# Um painel de cada vez: o segundo só traz o primeiro para a frente.
$primeiro = $false
$unico = New-Object Threading.Mutex $true, ((Get-NomeBandeja $Raiz) + ' painel'), ([ref]$primeiro)
if (-not $primeiro) {
    $outro = Get-ProcessosDaPasta $Raiz | Where-Object { $_.CommandLine -like '*\painel.ps1*' -and $_.ProcessId -ne $PID } | Select-Object -First 1
    if ($outro) { [void](New-Object -ComObject WScript.Shell).AppActivate([int]$outro.ProcessId) }
    exit 0
}
Start-Bandeja $Raiz
$dados = Join-Path $Raiz 'dados'
$modelos = @(Read-Json (Join-Path $PSScriptRoot 'modelos.json') | ForEach-Object { $_ })
$andamento = Join-Path $Raiz 'registro\modelo.json'
$script:tarefa = $null
$script:depois = $null
$script:ligada = $false
$script:primeira = -not (Read-Json (Join-Path $dados 'config.json')).escolhido

$funcoes = 'busca', 'navegador', 'arquivos', 'drive', 'gmail', 'terminal'

$j = New-Object Windows.Forms.Form -Property @{ Text = $NomeProduto; ClientSize = '540,642'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; Font = (New-Object Drawing.Font 'Segoe UI', 10); BackColor = 'White'; Icon = (Get-Icone) }
function Add-Peca($Tipo, $Propriedades) { $o = New-Object "Windows.Forms.$Tipo" -Property $Propriedades; $j.Controls.Add($o); $o }
$estado = Add-Peca Label @{ Text = (T 'painel.conferindo'); Location = '20,18'; Size = '500,28'; Font = (New-Object Drawing.Font 'Segoe UI Semibold', 13) }
$conversar = Add-Peca Button @{ Text = (T 'painel.abrir'); Location = '20,52'; Size = '240,40' }
$parar = Add-Peca Button @{ Text = (T 'botao.desligar'); Location = '270,52'; Size = '120,40' }
$explica = Add-Peca Label @{ Text = (T 'painel.explica'); Location = '20,48'; Size = '500,54'; ForeColor = 'DimGray' }
[void](Add-Peca Label @{ Text = (T 'painel.pode_usar'); Location = '20,108'; Size = '500,24' })
$caixas = @{}
$y = 134
foreach ($f in $funcoes) {
    $caixas[$f] = Add-Peca CheckBox @{ Text = (T "funcao.$f"); Location = "24,$y"; Size = '360,24' }
    [void](Add-Peca Label @{ Text = (T "funcao.$f.sobre"); Location = "42,$($y + 23)"; Size = '490,22'; ForeColor = 'DimGray'; Font = (New-Object Drawing.Font 'Segoe UI', 8.5) })
    $y += 50
}
$senha = Add-Peca Button @{ Text = (T 'painel.senha'); Location = "390,$(134 + 4 * 50 - 2)"; Size = '130,28' }
$senha.BringToFront()
[void](Add-Peca Label @{ Text = (T 'painel.modelo'); Location = '20,446'; Size = '64,24' })
$combo = Add-Peca ComboBox @{ Location = '88,442'; Size = '432,28'; DropDownStyle = 'DropDownList' }
foreach ($m in $modelos) { $q = Get-Quantizado $m; [void]$combo.Items.Add((T 'janela.modelo' $m.nome $m.gb ($q.Substring(0, 1).ToLower() + $q.Substring(1)))) }
$placa = Add-Peca Label @{ Location = '20,476'; Size = '500,20'; AutoEllipsis = $true; ForeColor = 'DimGray'; Font = (New-Object Drawing.Font 'Segoe UI', 8.5) }
$ritmo = Add-Peca Label @{ Location = '20,496'; Size = '500,20'; AutoEllipsis = $true; ForeColor = 'DimGray'; Font = $placa.Font }
$aplicar = Add-Peca Button @{ Text = (T 'painel.salvar'); Location = '20,526'; Size = '240,34' }
$fala = Add-Peca Label @{ Location = '20,568'; Size = '500,34'; ForeColor = 'DimGray' }
$tirar = Add-Peca LinkLabel @{ Text = (T 'janela.desinstalar'); Location = '20,610'; Size = '120,24' }

function Show-Momento {
    # Na primeira vez não há como abrir a conversa sem antes salvar as funções.
    $conversar.Visible = $parar.Visible = -not $script:primeira
    $explica.Visible = $script:primeira
    $aplicar.Text = T $(if ($script:primeira) { 'painel.salvar_abrir' } else { 'painel.salvar' })
    if ($script:primeira) { $estado.Text = T 'painel.escolha' }
}
Show-Momento

function Set-Livre([bool]$Sim) { foreach ($c in @($conversar, $parar, $aplicar, $combo, $senha, $tirar) + $caixas.Values) { $c.Enabled = $Sim } }
function Start-Tarefa([string[]]$Lista, [string]$Texto, [scriptblock]$Depois) {
    Set-Livre $false
    $fala.Text = $Texto
    $script:depois = $Depois
    $script:tarefa = Start-Servicos $Raiz $Lista
    $relogio.Start()
}
function Show-Config($c) {
    foreach ($f in $funcoes) { $caixas[$f].Checked = [bool]$c.funcoes.$f }
    $i = [array]::IndexOf(@($modelos.id), $c.modelo)
    if ($i -lt 0) { $script:modelos += [pscustomobject]@{ id = $c.modelo; nome = $c.modelo; gb = '?' }; [void]$combo.Items.Add($c.modelo); $i = $combo.Items.Count - 1 }
    $combo.SelectedIndex = $i
}
function Update-Estado {
    Start-Tarefa @('estado') '' {
        param($p)
        $e = $p.Saida.Result | ConvertFrom-Json
        $script:ligada = -not @($e.necessarios | Where-Object { -not $e.servicos.$_ })
        if (-not $script:primeira) {
            $estado.Text = $(if ($script:ligada) { T 'painel.ligada' } else { T 'painel.desligada' })
            $estado.ForeColor = $(if ($script:ligada) { 'ForestGreen' } else { 'DimGray' })
        }
        $conversar.Text = $(if ($script:ligada) { T 'painel.abrir' } else { T 'painel.ligar_abrir' })
        $placa.Text = $e.placa
        $ritmo.Text = @($e.velocidade -split "`n")[0]
        Show-Config $e.config
    }
}
function Open-Tudo {
    Start-Tarefa @('iniciar') (T 'painel.ligando') { Open-Conversa $Raiz; Update-Estado }
}
function Save-Escolhas {
    Start-Tarefa @('configurar', $script:arquivoNovo) (T 'painel.salvando') {
        if (-not $script:primeira) { Update-Estado; return }
        Start-Tarefa @('iniciar') (T 'painel.ligando') { Open-Conversa $Raiz; $script:tarefa = $null; $j.Close() }
    }
}
function Find-Drive {
    # O programa oficial do Google cria uma unidade própria ou uma pasta no perfil do usuário.
    foreach ($d in [IO.DriveInfo]::GetDrives()) { try { if ($d.IsReady -and $d.VolumeLabel -like 'Google Drive*') { return $d.RootDirectory.FullName } } catch {} }
    foreach ($n in 'Meu Drive', 'My Drive', 'Google Drive', 'Meine Ablage') { $p = Join-Path $env:USERPROFILE $n; if (Test-Path -LiteralPath $p) { return $p } }
}
function Set-Gmail {
    $p = Start-Process (Join-Path $Raiz 'programas\webui\Scripts\pythonw.exe') (ConvertTo-Argumentos @('-I', (Join-Path $PSScriptRoot 'gmail.py'), '--configurar', (Join-Path $dados 'gmail.bin'))) -PassThru
    while (-not $p.WaitForExit(100)) { [Windows.Forms.Application]::DoEvents() }
    Test-Path -LiteralPath (Join-Path $dados 'gmail.bin')
}

$relogio = New-Object Windows.Forms.Timer -Property @{ Interval = 250 }
$relogio.Add_Tick({
    if (-not $script:tarefa.HasExited) {
        if ($script:baixando) { $m = Read-Json $andamento; if ($m) { $fala.Text = T 'painel.baixando' ([math]::Round($m.feito / 1MB)) ([math]::Round($m.total / 1MB)) } }
        return
    }
    $relogio.Stop(); $script:baixando = $false
    $p = $script:tarefa; $d = $script:depois
    Set-Livre $true; $fala.Text = ''
    if ($p.ExitCode) {
        [void](Show-Caixa (Get-Frase $p) -Dono $j -Aviso)
        if ($d.ToString() -notmatch 'necessarios') { Update-Estado }
    }
    else { & $d $p }
})
# O modelo entra e sai da placa de vídeo conforme o uso: com o painel aberto, confere de novo a cada 5 segundos.
$script:olhar = $null
$vista = New-Object Windows.Forms.Timer -Property @{ Interval = 5000 }
$vista.Add_Tick({
    if ($script:olhar) {
        if (-not $script:olhar.HasExited) { return }
        if (-not $script:olhar.ExitCode) { $placa.Text = $script:olhar.Saida.Result.Trim() }
        $script:olhar = $null
    }
    if (-not $script:tarefa -or $script:tarefa.HasExited) { $script:olhar = Start-Servicos $Raiz @('placa') }
})
$vista.Start()
$conversar.Add_Click({ Open-Tudo })
$parar.Add_Click({ Start-Tarefa @('parar') (T 'painel.desligando') { Update-Estado } })
$senha.Add_Click({ Set-Livre $false; [void](Set-Gmail); Set-Livre $true })
$caixas.gmail.Add_Click({
    if ($caixas.gmail.Checked -and -not (Test-Path -LiteralPath (Join-Path $dados 'gmail.bin'))) { Set-Livre $false; $ok = Set-Gmail; Set-Livre $true; if (-not $ok) { $caixas.gmail.Checked = $false } }
})
$caixas.terminal.Add_Click({
    if ($caixas.terminal.Checked -and (Show-Caixa (T 'painel.aviso_terminal') @((T 'botao.ligar'), (T 'botao.cancelar')) 1 -Dono $j -Aviso) -ne 0) { $caixas.terminal.Checked = $false }
})
$caixas.drive.Add_Click({
    if (-not $caixas.drive.Checked) { return }
    $script:pastaDrive = Find-Drive
    if ($script:pastaDrive) { return }
    $r = Show-Caixa (T 'painel.aviso_drive') @((T 'botao.site'), (T 'botao.mostrar'), (T 'botao.cancelar')) 0 -Dono $j
    if ($r -eq 0) { Start-Process 'https://www.google.com/drive/download/' }
    if ($r -eq 1) {
        $d = New-Object Windows.Forms.FolderBrowserDialog -Property @{ Description = (T 'painel.pasta_drive') }
        if ($d.ShowDialog() -eq 'OK') { $script:pastaDrive = $d.SelectedPath; return }
    }
    $caixas.drive.Checked = $false
})
$aplicar.Add_Click({
    $novo = @{ funcoes = @{}; modelo = $modelos[$combo.SelectedIndex].id }
    foreach ($f in $funcoes) { $novo.funcoes[$f] = $caixas[$f].Checked }
    if ($script:pastaDrive) { $novo.pasta_drive = $script:pastaDrive }
    $script:arquivoNovo = Join-Path $dados 'mudancas.json'
    Write-Json $script:arquivoNovo $novo
    $atual = (Read-Json (Join-Path $dados 'config.json')).modelo
    if ($novo.modelo -ne $atual) {
        Remove-Item -LiteralPath $andamento -ErrorAction SilentlyContinue
        Start-Tarefa @('baixar-modelo', $andamento, $novo.modelo) (T 'painel.preparando') {
            Start-Tarefa @('otimizar', $modelos[$combo.SelectedIndex].id, '--se-precisar') (T 'painel.otimizando') { Save-Escolhas }
        }
        $script:baixando = $true
    } else { Save-Escolhas }
})
$tirar.Add_LinkClicked({
    Start-Process $PowerShellExe "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $PSScriptRoot 'desinstalar.ps1')`"" -WorkingDirectory $env:SystemRoot -WindowStyle Hidden
    $j.Close()
})
$j.Add_Shown({ Update-Estado })
$j.Add_FormClosing({
    param($o, $e)
    if ($script:tarefa -and -not $script:tarefa.HasExited) { [void](Show-Caixa (T 'painel.espere') -Dono $j); $e.Cancel = $true }
})
[void]$j.ShowDialog()
