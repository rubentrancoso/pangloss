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
$maquina = Get-Maquina
$andamento = Join-Path $Raiz 'registro\modelo.json'
$script:tarefa = $null
$script:depois = $null
$script:ligada = $false
$script:primeira = -not (Read-Json (Join-Path $dados 'config.json')).escolhido

$funcoes = 'busca', 'navegador', 'arquivos', 'drive', 'gmail', 'terminal'

$j = New-Object Windows.Forms.Form -Property @{ Text = $NomeProduto; ClientSize = '540,670'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; Font = (New-Object Drawing.Font 'Segoe UI', 10); BackColor = 'White'; Icon = (Get-Icone) }
function Add-Peca($Tipo, $Propriedades) { $o = New-Object "Windows.Forms.$Tipo" -Property $Propriedades; $lugar.Controls.Add($o); $o }
$lugar = $j
$estado = Add-Peca Label @{ Text = (T 'painel.conferindo'); Location = '20,18'; Size = '500,28'; Font = (New-Object Drawing.Font 'Segoe UI Semibold', 13) }
$conversar = Add-Peca Button @{ Text = (T 'painel.abrir'); Location = '20,52'; Size = '240,40' }
$parar = Add-Peca Button @{ Text = (T 'botao.desligar'); Location = '270,52'; Size = '120,40' }
$explica = Add-Peca Label @{ Text = (T 'painel.explica'); Location = '20,48'; Size = '500,54'; ForeColor = 'DimGray' }
# O que já existia fica na primeira aba; o que é experimental, separado, na segunda.
$abas = Add-Peca TabControl @{ Location = '8,102'; Size = '524,488' }
$abaUso = New-Object Windows.Forms.TabPage -Property @{ Text = (T 'painel.aba_uso'); BackColor = 'White' }
$abaVoz = New-Object Windows.Forms.TabPage -Property @{ Text = (T 'painel.aba_voz'); BackColor = 'White' }
$abas.TabPages.AddRange(@($abaUso, $abaVoz))
$lugar = $abaUso
$caixas = @{}
$y = 4
foreach ($f in $funcoes) {
    $caixas[$f] = Add-Peca CheckBox @{ Text = (T "funcao.$f"); Location = "12,$y"; Size = '360,24' }
    [void](Add-Peca Label @{ Text = (T "funcao.$f.sobre"); Location = "30,$($y + 22)"; Size = '490,16'; ForeColor = 'DimGray'; Font = (New-Object Drawing.Font 'Segoe UI', 8.5) })
    $y += 40
}
$senha = Add-Peca Button @{ Text = (T 'painel.senha'); Location = "378,162"; Size = '130,24' }
$miuda = New-Object Drawing.Font 'Segoe UI', 9
$memoria = Add-Peca ComboBox @{ Location = '8,248'; Size = '150,26'; DropDownStyle = 'DropDownList'; MaxDropDownItems = 14; Font = $miuda }
$video = Add-Peca ComboBox @{ Location = '162,248'; Size = '142,26'; DropDownStyle = 'DropDownList'; MaxDropDownItems = 14; Font = $miuda }
$onde = Add-Peca ComboBox @{ Location = '308,248'; Size = '118,26'; DropDownStyle = 'DropDownList'; Font = $miuda }
$livres = Add-Peca CheckBox @{ Location = '430,247'; Size = '78,25'; Font = $miuda }
$dica = New-Object Windows.Forms.ToolTip
New-BotaoLivres $livres $dica
Show-Filtros $memoria $video $onde $maquina $dica
$filtrar = { if ($modeloAtual) { Show-Modelos $vistos[$combo.SelectedIndex].id } }
foreach ($p in $memoria, $video, $onde) { $p.Add_SelectionChangeCommitted($filtrar) }
$livres.Add_CheckedChanged($filtrar)
[void](Add-Peca Label @{ Text = (T 'painel.modelo'); Location = '8,284'; Size = '64,24' })
$combo = Add-Peca ComboBox @{ Location = '76,280'; Size = '432,28'; DropDownStyle = 'DropDownList'; MaxDropDownItems = 20 }
# O que o modelo escolhido oferece e o que ele custa neste computador.
$vale = Add-Peca Label @{ Location = '8,314'; Size = '500,22'; AutoEllipsis = $true }
$custa = Add-Peca Label @{ Location = '8,335'; Size = '500,49'; ForeColor = 'DimGray'; Font = (New-Object Drawing.Font 'Segoe UI', 8.5) }
$placa = Add-Peca Label @{ Location = '8,384'; Size = '500,20'; AutoEllipsis = $true; ForeColor = 'DimGray'; Font = (New-Object Drawing.Font 'Segoe UI', 8.5) }
$ritmo = Add-Peca Label @{ Location = '8,404'; Size = '500,20'; AutoEllipsis = $true; ForeColor = 'DimGray'; Font = $placa.Font }
$ajudar = Add-Peca CheckBox @{ Text = (T 'ajudar.caixa'); Location = '12,428'; Size = '366,24' }
$oque = Add-Peca LinkLabel @{ Text = (T 'ajudar.link'); Location = '378,429'; Size = '130,22'; TextAlign = 'MiddleRight' }
$oque.Add_LinkClicked({ Show-Ajudar $j })
$lugar = $abaVoz
$voz = Read-Json (Join-Path $PSScriptRoot 'voz.json')
$quadro = Add-Peca Panel @{ Location = '8,8'; Size = '500,172'; BackColor = 'LemonChiffon'; BorderStyle = 'FixedSingle' }
$lugar = $quadro
[void](Add-Peca Label @{ Text = [char]0x26A0 + ' ' + (T 'voz.titulo'); Location = '8,6'; Size = '480,24'; ForeColor = 'SaddleBrown'; Font = (New-Object Drawing.Font 'Segoe UI Semibold', 11) })
[void](Add-Peca Label @{ Text = (T 'voz.aviso'); Location = '8,32'; Size = '482,136'; Font = $miuda })
$lugar = $abaVoz
$vozLigada = Add-Peca CheckBox @{ Text = (T 'voz.ligar'); Location = '12,190'; Size = '490,24' }
$vozFrase = Add-Peca Label @{ Text = (T 'voz.linguas'); Location = '8,220'; Size = '500,22' }
$vozLinguas = Add-Peca CheckedListBox @{ Location = '12,244'; Size = '492,152'; CheckOnClick = $true; MultiColumn = $true; ColumnWidth = 163; IntegralHeight = $false }
foreach ($l in $voz.linguas) { [void]$vozLinguas.Items.Add($l.nome) }
$vozTamanho = Add-Peca Label @{ Location = '8,402'; Size = '500,20'; ForeColor = 'DimGray'; Font = $placa.Font }
$vozPagina = Add-Peca LinkLabel @{ Text = (T 'voz.pagina'); Location = '8,426'; Size = '300,22' }
$vozPagina.Add_LinkClicked({ Start-Process $voz.pagina })
$lugar = $j
$aplicar = Add-Peca Button @{ Text = (T 'painel.salvar'); Location = '20,596'; Size = '240,34' }
$fala = Add-Peca Label @{ Location = '20,634'; Size = '500,34'; ForeColor = 'DimGray' }
$tirar = Add-Peca LinkLabel @{ Text = (T 'janela.desinstalar'); Location = '370,602'; Size = '150,24'; TextAlign = 'MiddleRight' }

function Show-Momento {
    # Na primeira vez não há como abrir a conversa sem antes salvar as funções.
    $conversar.Visible = $parar.Visible = -not $script:primeira
    $explica.Visible = $script:primeira
    $aplicar.Text = T $(if ($script:primeira) { 'painel.salvar_abrir' } else { 'painel.salvar' })
    if ($script:primeira) { $estado.Text = T 'painel.escolha' }
}
Show-Momento

function Set-Livre([bool]$Sim) { foreach ($c in @($conversar, $parar, $aplicar, $memoria, $video, $onde, $livres, $combo, $senha, $tirar, $ajudar, $vozLigada) + $caixas.Values) { $c.Enabled = $Sim }; Show-Voz $Sim }
function Get-LinguasVoz { @($vozLinguas.CheckedIndices | ForEach-Object { $voz.linguas[$_] }) }
function Show-Voz([bool]$Livre) {
    $vozFrase.Enabled = $vozLinguas.Enabled = $Livre -and $vozLigada.Checked
    $l = @(Get-LinguasVoz)
    $nomes = @($voz.sempre) + $(if ($l.Count -gt 1) { $voz.varias }) + @($l.modelo | Sort-Object -Unique) | Where-Object { $_ }
    $falta = 0
    foreach ($n in $nomes) { $a = $voz.arquivos.$n; if (-not (Test-Path -LiteralPath (Join-Path $Raiz "programas\voz\$($a.sha256.Substring(0, 8))-$n"))) { $falta += $a.tamanho } }
    $vozTamanho.Text = $(if (-not $vozLigada.Checked -or -not $l.Count) { '' } elseif ($falta) { T 'voz.a_baixar' ([math]::Ceiling($falta / 1MB)) } else { T 'voz.ja_baixado' })
}
function Start-Tarefa([string[]]$Lista, [string]$Texto, [scriptblock]$Depois) {
    Set-Livre $false
    $fala.Text = $Texto
    $script:depois = $Depois
    $script:tarefa = Start-Servicos $Raiz $Lista
    $relogio.Start()
}
function Show-Config($c) {
    foreach ($f in $funcoes) { $caixas[$f].Checked = [bool]$c.funcoes.$f }
    $ajudar.Checked = [bool]$c.ajudar
    $vozLigada.Checked = [bool]$c.voz.ligada
    # Quem ainda não escolheu encontra marcada a língua do Pangloss.
    $marcar = @($c.voz.linguas | Where-Object { $_ }); if (-not $marcar) { $marcar = @($Idioma) }
    for ($i = 0; $i -lt $voz.linguas.Count; $i++) { $vozLinguas.SetItemChecked($i, $marcar -contains $voz.linguas[$i].id) }
    Show-Voz $true
    # Refeito a cada vez: uma medição nova muda as velocidades e a recomendação.
    $script:modeloAtual = $c.modelo
    $script:modelos = @(Add-ModeloAtual $modelos $c.modelo)
    $script:medicao = Get-Ritmo $c $maquina $modelos
    $script:melhor = $modelos | Where-Object id -eq (Get-ModeloSugerido $maquina $medicao $modelos)
    Show-Modelos $c.modelo
}
function Show-Modelos([string]$Id) {
    # Só os que passam no filtro. Se ele escondeu o escolhido, volta para o modelo em uso, que aparece sempre.
    $script:vistos = @(Select-Modelos $modelos $maquina $memoria.Tag[$memoria.SelectedIndex] $video.Tag[$video.SelectedIndex] $modeloAtual $livres.Checked $onde.SelectedIndex $Raiz)
    $combo.BeginUpdate(); $combo.Items.Clear()
    foreach ($m in $vistos) {
        $v = Get-Velocidade $m $maquina $medicao
        $s = Get-Situacao $m $maquina $melhor $v
        [void]$combo.Items.Add("$(Get-Sinal (Test-Baixado $Raiz $m.id)) " + ((@($m.nome, $(if ($s -ne 'fora') { T "aqui.$s" $m.ram }), (Format-Velocidade $v)) | Where-Object { $_ }) -join '  -  '))
    }
    $combo.EndUpdate()
    $combo.SelectedIndex = [array]::IndexOf(@($vistos.id), $(if ($vistos.id -contains $Id) { $Id } else { $modeloAtual }))
}
function Show-Modelo {
    if ($combo.SelectedIndex -lt 0) { return }
    $m = $vistos[$combo.SelectedIndex]
    $v = Get-Velocidade $m $maquina $medicao
    $s = Get-Situacao $m $maquina $melhor $v
    $partes = @($(if ($s -ne 'fora') { T "aqui.$s" $m.ram }), $(if ($v) { T $(if ($v.Medida) { 'painel.medida' } else { 'painel.estimada' }) (Format-Velocidade $v) }))
    if ($m.id -ne $modeloAtual) {
        $a = Get-Velocidade ($modelos | Where-Object id -eq $modeloAtual) $maquina $medicao
        if ($v -and $a) { $partes += T 'painel.atual_faz' (Format-Velocidade $a) }
    }
    $vale.Text = @($partes | Where-Object { $_ }) -join ' · '
    $vale.ForeColor = $(switch ($s) { 'memoria' { 'Firebrick' } 'lento' { 'DarkGoldenrod' } 'fora' { 'DimGray' } default { 'ForestGreen' } })
    $custa.Text = ''
    if (-not $m.gb) { return }
    $q = Get-Quantizado $m
    $baixar = $(if (Test-Baixado $Raiz $m.id) { 'painel.ja_baixado' } else { 'painel.a_baixar' })
    $custa.Text = $m.para.$Idioma + "`n" + (@((T $baixar ([double]$m.gb).ToString('0.0', $Cultura)), (T 'painel.pede' $m.ram), (T 'painel.quantizado' ($q.Substring(0, 1).ToLower() + $q.Substring(1)))) -join ' · ')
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
        # Quem acabou de permitir já manda o primeiro envio. Na primeira vez, só depois de a IA estar ligada.
        if (-not $script:primeira) { if ($script:permitiu) { [void](Start-Envio $Raiz) }; Update-Estado; return }
        Start-Tarefa @('iniciar') (T 'painel.ligando') { if ($script:permitiu) { [void](Start-Envio $Raiz) }; Open-Conversa $Raiz; $script:tarefa = $null; $j.Close() }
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
        if ($script:baixando) { $m = Read-Json $andamento; if ($m) { $fala.Text = T $script:baixando ([math]::Round($m.feito / 1MB)) ([math]::Round($m.total / 1MB)) } }
        return
    }
    $relogio.Stop(); $script:baixando = ''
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
$combo.Add_SelectedIndexChanged({ Show-Modelo })
$vozLigada.Add_CheckedChanged({ Show-Voz $vozLigada.Enabled })
# O aviso chega antes de a marca mudar; por isso a conta fica para logo depois. Vale para o mouse e para o teclado.
$vozLinguas.Add_ItemCheck({ if ($j.IsHandleCreated) { [void]$j.BeginInvoke([Action]{ Show-Voz $vozLigada.Enabled }) } })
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
function Save-Modelo {
    if ($script:modeloNovo -eq $modeloAtual) { Save-Escolhas; return }
    Remove-Item -LiteralPath $andamento -ErrorAction SilentlyContinue
    Start-Tarefa @('baixar-modelo', $andamento, $script:modeloNovo) (T 'painel.preparando') {
        Start-Tarefa @('otimizar', $script:modeloNovo, '--se-precisar') (T 'painel.otimizando') { Save-Escolhas }
    }
    $script:baixando = 'painel.baixando'
}
$aplicar.Add_Click({
    $linguas = @((Get-LinguasVoz) | ForEach-Object { $_.id })
    if ($vozLigada.Checked -and -not $linguas) { $abas.SelectedTab = $abaVoz; [void](Show-Caixa (T 'voz.escolha') -Dono $j -Aviso); return }
    $novo = @{ funcoes = @{}; modelo = $vistos[$combo.SelectedIndex].id; ajudar = $ajudar.Checked; voz = @{ ligada = $vozLigada.Checked; linguas = $linguas } }
    foreach ($f in $funcoes) { $novo.funcoes[$f] = $caixas[$f].Checked }
    if ($script:pastaDrive) { $novo.pasta_drive = $script:pastaDrive }
    $script:arquivoNovo = Join-Path $dados 'mudancas.json'
    Write-Json $script:arquivoNovo $novo
    $atual = Read-Json (Join-Path $dados 'config.json')
    $script:permitiu = $novo.ajudar -and -not $atual.ajudar
    $script:modeloNovo = $novo.modelo
    if (-not $vozLigada.Checked) { Save-Modelo; return }
    Remove-Item -LiteralPath $andamento -ErrorAction SilentlyContinue
    Start-Tarefa (@('baixar-voz', $andamento) + $linguas) (T 'voz.preparando') { Save-Modelo }
    $script:baixando = 'voz.baixando'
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
