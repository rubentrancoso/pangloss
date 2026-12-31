# Janela do instalador: escolher modelo e pasta, acompanhar e abrir. Também desinstala.
# Quem faz o trabalho são o instalar.ps1 e o desinstalar.ps1.
. (Join-Path $PSScriptRoot 'comum.ps1')
$Instalador = $true   # janelas com o ícone da engrenagem
Initialize-Janelas
$modelos = @(Read-Json (Join-Path $PSScriptRoot 'modelos.json') | ForEach-Object { $_ })
$maquina = Get-Maquina
$anterior = (Get-ItemProperty -Path $ChaveWindows -ErrorAction SilentlyContinue).InstallLocation
if (-not $anterior) { $anterior = (Get-ItemProperty -Path $ChaveGuardado -ErrorAction SilentlyContinue).Pasta }
if ($env:PANGLOSS_PASTA) { $anterior = $env:PANGLOSS_PASTA }   # aberto de dentro de uma instalação: é dela que se trata
$pastaInicial = if ($anterior -and (Test-Instalacao $anterior)) { $anterior } else { Join-Path $env:LOCALAPPDATA 'Pangloss' }
$andamento = Join-Path ([IO.Path]::GetTempPath()) "pangloss-$PID.json"
$script:motor = $null

Set-Idioma '' $pastaInicial
$soTirar = $env:PANGLOSS_SO_TIRAR -eq '1' -and (Test-Instalacao $pastaInicial)   # aberto pelo uninstall.exe
$atualizar = $env:PANGLOSS_ATUALIZAR -eq '1' -and (Test-Instalacao $pastaInicial)   # aberto pelo ícone ao lado do relógio
$pronto = $env:PANGLOSS_PRONTO   # o sinal que o PanglossSetup.exe espera para fechar a janelinha dele
Remove-Item Env:PANGLOSS_* -ErrorAction SilentlyContinue   # valem só para esta janela, não para o que ela abrir
# Quem já mediu a velocidade aqui recebe a sugestão e as velocidades a partir dela.
$configAntes = Read-Json (Join-Path $pastaInicial 'dados\config.json')
$ritmo = Get-Ritmo $configAntes $maquina $modelos
$sugerido = Get-ModeloSugerido $maquina $ritmo $modelos
$modeloAtual = [string]$configAntes.modelo
if ($atualizar) { $modelos = @(Add-ModeloAtual $modelos $modeloAtual) }
$versaoNova = (Read-Json (Join-Path $PSScriptRoot 'versoes.json')).produto
function Test-PelaMetade { Test-Path -LiteralPath (Join-Path $pasta.Text 'antes\em-andamento') }   # a troca não terminou nem voltou atrás
if ($atualizar) {
    $primeira = $false
    $unica = New-Object Threading.Mutex $true, ((Get-NomeBandeja $pastaInicial) + ' atualizar'), ([ref]$primeira)
    if (-not $primeira) { return }
}
$script:medido = ''
$script:momento = $(if ($atualizar) { 'escolher' } else { 'inicio' })   # escolher (só ao atualizar), inicio, parou ou feito: decide o que está escrito nos botões

$j = New-Object Windows.Forms.Form -Property @{ ClientSize = '560,640'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; Font = (New-Object Drawing.Font 'Segoe UI', 10); BackColor = 'White'; Icon = (Get-Icone) }
function Add-Peca($Tipo, $Propriedades) { $o = New-Object "Windows.Forms.$Tipo" -Property $Propriedades; $j.Controls.Add($o); $o }
$lingua = Add-Peca ComboBox @{ Location = '420,14'; Size = '120,28'; DropDownStyle = 'DropDownList' }
foreach ($l in $Linguas.Values) { [void]$lingua.Items.Add($l) }
$falar = Add-Peca LinkLabel @{ Location = '18,18'; Size = '390,24' }
$falar.Add_LinkClicked({ Start-Process $Contato })
$chamada = Add-Peca Label @{ Location = '20,48'; Size = '520,28'; Font = (New-Object Drawing.Font 'Segoe UI Semibold', 13) }
$resumo = Add-Peca Label @{ Location = '20,80'; Size = '520,42' }
$miuda = New-Object Drawing.Font 'Segoe UI', 9
$memoria = Add-Peca ComboBox @{ Location = '20,125'; Size = '156,26'; DropDownStyle = 'DropDownList'; MaxDropDownItems = 14; Font = $miuda }
$video = Add-Peca ComboBox @{ Location = '180,125'; Size = '148,26'; DropDownStyle = 'DropDownList'; MaxDropDownItems = 14; Font = $miuda }
$onde = Add-Peca ComboBox @{ Location = '332,125'; Size = '124,26'; DropDownStyle = 'DropDownList'; Font = $miuda }
$livres = Add-Peca CheckBox @{ Location = '460,124'; Size = '80,25'; Font = $miuda }
$dica = New-Object Windows.Forms.ToolTip
$livres.Add_CheckedChanged({ Show-Lista })
foreach ($p in $memoria, $video, $onde) { $p.Add_SelectionChangeCommitted({ Show-Lista }) }
$lista = Add-Peca ListView @{ Location = '20,160'; Size = '520,156'; View = 'Details'; FullRowSelect = $true; MultiSelect = $false; HideSelection = $false; HeaderStyle = 'Nonclickable'; Font = $miuda; ShowItemToolTips = $true }
foreach ($l in 26, 194, 66, 82, 130) { [void]$lista.Columns.Add('', $l) }
$sobre = Add-Peca Label @{ Location = '20,320'; Size = '520,62'; ForeColor = 'DimGray' }
$resultado = Add-Peca Label @{ Location = '20,130'; Size = '520,252'; Visible = $false }   # no fim, no lugar da lista: a velocidade medida
$rotulo = Add-Peca Label @{ Location = '20,388'; Size = '520,22' }
$pasta = Add-Peca TextBox @{ Text = $pastaInicial; Location = '20,412'; Size = '400,26' }
$mudar = Add-Peca Button @{ Location = '430,410'; Size = '110,30' }
$ajudar = Add-Peca CheckBox @{ Location = '22,448'; Size = '388,24' }
$oque = Add-Peca LinkLabel @{ Location = '410,449'; Size = '130,22'; TextAlign = 'MiddleRight' }
$oque.Add_LinkClicked({ Show-Ajudar $j })
$barra = Add-Peca ProgressBar @{ Location = '20,490'; Size = '520,18'; Maximum = 1000 }
$fala = Add-Peca Label @{ Location = '20,514'; Size = '520,66' }
$acao = Add-Peca Button @{ Location = '390,594'; Size = '150,34' }
$sair = Add-Peca Button @{ Location = '240,594'; Size = '140,34' }
$tirar = Add-Peca Button @{ Location = '20,594'; Size = '130,34' }
$convite = Add-Peca LinkLabel @{ Location = '20,589'; Size = '215,44'; TextAlign = 'MiddleLeft'; Visible = $false }   # só no fim, no lugar do botão de desinstalar
$convite.Add_LinkClicked({ Start-Process $Comunidade })
if ($soTirar) {
    # Sem modelo, sem mudar de pasta e sem Instalar: o resto sobe para o lugar que sobrou.
    $resumo.Visible = $memoria.Visible = $video.Visible = $livres.Visible = $lista.Visible = $sobre.Visible = $mudar.Visible = $acao.Visible = $ajudar.Visible = $oque.Visible = $false
    $pasta.ReadOnly = $true; $pasta.Width = 520
    $tirar.Bounds = $acao.Bounds
    foreach ($p in $rotulo, $pasta) { $p.Top -= 292 }
    foreach ($p in $barra, $fala, $sair, $tirar) { $p.Top -= 318 }
    $j.ClientSize = '560,322'
}
if ($atualizar) {
    # Primeiro a pergunta: ficar com o modelo ou trocar. Depois só o andamento e um botão. O resto já foi escolhido na instalação.
    foreach ($p in $lingua, $rotulo, $pasta, $mudar, $tirar) { $p.Visible = $false }
    foreach ($p in $chamada, $resumo, $lista, $sobre, $barra, $fala) { $p.Width = 640 }
    $resumo.Height = 62
    $n = 0; foreach ($l in 26, 210, 68, 86, 134) { $lista.Columns[$n++].Width = $l }
    [void]$lista.Columns.Add('', 92)
    $memoria.Top = $video.Top = $onde.Top = 146; $livres.Top = 145
    $lista.Top = 182; $lista.Height = 226; $sobre.Top = 414
    $barra.Top = 134
    $ajudar.Top = 530; $ajudar.Width = 500; $oque.Top = 531; $oque.Left = 530
    $ajudar.Checked = [bool]$configAntes.ajudar
}
function Set-Tela {
    # Ao atualizar, a mesma janela tem duas formas: a escolha e o andamento.
    $escolher = $script:momento -eq 'escolher'
    $memoria.Visible = $video.Visible = $onde.Visible = $livres.Visible = $lista.Visible = $sobre.Visible = $ajudar.Visible = $oque.Visible = $escolher
    $barra.Visible = -not $escolher
    $fala.Top, $fala.Height, $base = if ($escolher) { 480, 46, 564 } else { 160, 90, 262 }
    $j.ClientSize = "680,$($base + 48)"
    $sair.Top = $acao.Top = $base
    $acao.Left = 510
    $sair.Left = if ($escolher -or $script:momento -eq 'parou') { 360 } else { 510 }
}
$script:escolha = $(if ($atualizar -and $modeloAtual) { $modeloAtual } else { $sugerido })
$script:vistos = @()   # os que passam no filtro, na ordem das linhas
function Select-Modelo([string]$Id) {
    # Antes de a janela abrir, a lista não avisa a mudança nem desmarca a linha anterior: por isso tudo é feito aqui.
    $script:escolha = $Id
    $qual = [array]::IndexOf(@($vistos.id), $Id)
    foreach ($l in @($lista.Items)) { if ($l.Index -ne $Qual) { $l.Selected = $false } }
    $lista.Items[$Qual].Selected = $lista.Items[$Qual].Focused = $true
    $lista.EnsureVisible($Qual)
    Update-Modelo
}
function Update-Pasta([switch]$SoTexto) {
    # O botão de desinstalar só aparece quando a pasta escolhida tem um Pangloss.
    # (Antes de a janela abrir, .Visible responde sempre falso: por isso a variável.)
    $tem = [bool](Test-Instalacao $pasta.Text)
    $tirar.Visible = $tem
    if ($tem -and -not $SoTexto) {
        # Quem já usava volta com o mesmo modelo.
        $antes = Read-Json (Join-Path $pasta.Text 'dados\config.json')
        if ($modelos.id -contains $antes.modelo) { $script:modeloAtual = $script:escolha = $antes.modelo; Show-Lista }
        $ajudar.Checked = [bool]$antes.ajudar
    }
    $fala.Text = $(if ($soTirar) { T 'janela.tirar' } elseif ($tem) { T 'janela.ja_existe' } else { T 'janela.desligadas' })
}
function Update-Modelo {
    # Ao trocar de linha, a lista avisa uma vez sem nada marcado: vale a última escolha.
    if ($lista.SelectedIndices.Count) { $script:escolha = $vistos[$lista.SelectedIndices[0]].id }
    $m = $modelos | Where-Object id -eq $script:escolha
    $pouca = -not (Test-Cabe $m $maquina)
    $sobre.Text = "$($m.para.$Idioma) $(if ($pouca) { T 'janela.pouca_memoria' $m.ram })"
    $sobre.ForeColor = $(if ($pouca) { 'Firebrick' } else { 'DimGray' })
    if ($script:momento -ne 'escolher') { return }
    # O que a escolha custa.
    $fica = $m.id -eq $modeloAtual
    $acao.Text = T $(if ($fica) { 'atualizar.manter' } else { 'atualizar.trocar' })
    $fala.Text = $(if ($fica) { T 'atualizar.fica' } elseif (Test-Baixado $pasta.Text $m.id) { T 'atualizar.ja_baixado' } else { T 'atualizar.baixa' ([double]$m.gb).ToString('0.0', $Cultura) })
}
function Show-Lista {
    $n = 0
    foreach ($c in @('modelo', 'tamanho', 'quantizado', 'aqui', 'velocidade')[0..($lista.Columns.Count - 2)]) { $lista.Columns[++$n].Text = T "lista.$c" }
    # Depois de começar, o escolhido fica à vista mesmo que o download o tenha tirado do filtro.
    $ficam = @($modeloAtual) + @($(if ($script:momento -notin 'escolher', 'inicio') { $script:escolha }))
    $script:vistos = @(Select-Modelos $modelos $maquina $memoria.Tag[$memoria.SelectedIndex] $video.Tag[$video.SelectedIndex] $ficam $livres.Checked $onde.SelectedIndex $pasta.Text)
    if ($script:momento -ne 'feito') { $acao.Enabled = [bool]$vistos }
    if (-not $vistos) { $lista.Items.Clear(); $sobre.Text = T 'filtro.vazio'; $sobre.ForeColor = 'DimGray'; return }
    # Se o filtro escondeu o escolhido, vale o modelo em uso, o recomendado, a versão abliterada dele ou o maior que roda aqui, nesta ordem. Um que não cabe, só se não houver outro.
    $escolhido = @(@($script:escolha, $modeloAtual, $sugerido) + @($modelos | Where-Object original -eq $sugerido).id + @($vistos | Where-Object { Test-Cabe $_ $maquina } | Sort-Object gb -Descending).id + $vistos[0].id | Where-Object { $vistos.id -contains $_ })[0]
    $lista.BeginUpdate(); $lista.Items.Clear()
    $melhor = $modelos | Where-Object id -eq $sugerido
    foreach ($m in $vistos) {
        $v = Get-Velocidade $m $maquina $ritmo
        $s = Get-Situacao $m $maquina $melhor $v
        $aqui = Test-Baixado $pasta.Text $m.id
        $nome = $(if ($atualizar -and $m.id -eq $modeloAtual) { T 'lista.atual' $m.nome } else { $m.nome })
        $linha = New-Object Windows.Forms.ListViewItem (, [string[]]((Get-Sinal $aqui), $nome, $(if ($m.gb) { '{0} GB' -f ([double]$m.gb).ToString('0.0', $Cultura) }), $(if ($m.bits) { Get-Quantizado $m }), $(if ($s -ne 'fora') { T "aqui.$s" $m.ram }), $(if ($v) { Format-Velocidade $v } else { '-' })))
        $linha.ToolTipText = T $(if ($aqui) { 'filtro.onde.aqui' } else { 'filtro.onde.nuvem' })
        $linha.UseItemStyleForSubItems = $false
        foreach ($p in $linha.SubItems) { $p.ForeColor = $(if ($s -in 'lento', 'memoria') { 'DimGray' } else { 'Black' }) }
        $linha.SubItems[0].ForeColor = $(if ($aqui) { 'ForestGreen' } else { 'Gray' })
        [void]$lista.Items.Add($linha)
    }
    $lista.EndUpdate()
    Select-Modelo $escolhido
}
function Update-Atualizacao {
    $j.Text = T 'atualizar.titulo' $versaoNova
    $chamada.Text = T 'atualizar.titulo' $versaoNova
    $falar.Text = T 'janela.contato'
    $resumo.Text = T $(if ($script:momento -ne 'escolher') { 'atualizar.resumo' } elseif ($ritmo.Contas) { 'atualizar.escolher' } else { 'atualizar.escolher_sem' })
    Set-Tela
    $sair.Text = T $(if ($script:momento -in 'escolher', 'inicio') { 'botao.cancelar' } else { 'janela.fechar' })
    $acao.Text = T 'botao.tentar'
    $acao.Visible = $script:momento -in 'escolher', 'parou'
    if ($script:momento -eq 'escolher') { Show-Lista }
    if ($script:momento -eq 'feito') {
        $fala.Text = (T 'atualizar.pronto' $versaoNova) + "`n`n" + $script:medido
        # A janela cresce com o resultado da medição.
        $falta = $fala.GetPreferredSize((New-Object Drawing.Size $fala.Width, 0)).Height + 6 - $fala.Height
        if ($falta -gt 0) { $j.Height += $falta; $fala.Height += $falta; $sair.Top += $falta; $acao.Top += $falta }
        $convite.Text = T 'janela.comunidade'
        $convite.Top = $sair.Top - 5; $convite.Width = 480; $convite.Visible = $true
    }
}
function Update-Textos {
    $ajudar.Text = T 'ajudar.caixa'; $oque.Text = T 'ajudar.link'
    Show-Filtros $memoria $video $onde $maquina $dica; New-BotaoLivres $livres $dica
    if ($atualizar) { Update-Atualizacao; return }
    # Reescreve a janela inteira na língua escolhida.
    $j.Text = T $(if ($soTirar) { 'apagar.titulo' } else { 'janela.titulo' })
    $chamada.Text = T $(if ($soTirar) { 'apagar.titulo' } else { 'janela.chamada' })
    $falar.Text = T 'janela.contato'
    $resumo.Text = $(if ($maquina.Video) { T 'janela.maquina_video' $maquina.Ram $maquina.Video } else { T 'janela.maquina' $maquina.Ram })
    Show-Lista
    $resultado.Text = $script:medido
    $resultado.Visible = $script:momento -eq 'feito' -and $script:medido
    $memoria.Visible = $video.Visible = $onde.Visible = $livres.Visible = $lista.Visible = $sobre.Visible = -not ($script:momento -eq 'feito' -and $script:medido) -and -not $soTirar
    $ajudar.Visible = $oque.Visible = -not $soTirar -and $script:momento -ne 'feito'
    $rotulo.Text = T 'janela.pasta'
    $mudar.Text = T 'janela.mudar'
    $tirar.Text = T 'janela.desinstalar'
    $convite.Text = T 'janela.comunidade'
    $convite.Visible = $script:momento -eq 'feito'
    # Quem já usava volta com as funções escolhidas; os outros podem deixar a escolha para depois.
    $volta = $script:momento -eq 'feito' -and (Read-Json (Join-Path $pasta.Text 'dados\config.json')).escolhido
    $sair.Text = T $(if ($script:momento -ne 'feito') { 'botao.cancelar' } elseif ($volta) { 'janela.fechar' } else { 'janela.depois' })
    $acao.Text = T $(switch ($script:momento) { 'feito' { 'janela.abrir' } 'parou' { 'botao.tentar' } default { 'janela.instalar' } })
    Update-Pasta -SoTexto
    if ($script:momento -eq 'feito') { $fala.Text = T $(if ($volta) { 'janela.pronto_volta' } else { 'janela.pronto' }); $tirar.Visible = $false }
    if ($script:momento -eq 'parou') { $fala.Text = T 'janela.parou' }
}
$lista.Add_SelectedIndexChanged({ Update-Modelo })
$lista.Add_MouseUp({ if (-not $lista.SelectedIndices.Count) { Select-Modelo $script:escolha } })   # clique no vazio não desmarca
$j.Add_Shown({
    $j.Refresh()
    if ($pronto) { try { $s = [Threading.EventWaitHandle]::OpenExisting($pronto); [void]$s.Set(); $s.Dispose() } catch {} }
    if ($atualizar) { $j.Activate(); $acao.Focus() | Out-Null }
    if ($vistos) { $lista.EnsureVisible([array]::IndexOf(@($vistos.id), $script:escolha)) }
})
Update-Textos
if (-not $atualizar) { Update-Pasta }
$pasta.Add_TextChanged({ $script:momento = 'inicio'; Update-Textos; Update-Pasta })
$lingua.SelectedIndex = [array]::IndexOf(@($Linguas.Keys), $Idioma)
$lingua.Add_SelectedIndexChanged({ Set-Idioma @($Linguas.Keys)[$lingua.SelectedIndex]; Update-Textos })
$mudar.Add_Click({
    $d = New-Object Windows.Forms.FolderBrowserDialog -Property @{ Description = (T 'janela.escolher_pasta') }
    if ($d.ShowDialog() -eq 'OK') { $pasta.Text = $(if (Test-Instalacao $d.SelectedPath) { $d.SelectedPath } else { Join-Path $d.SelectedPath 'Pangloss' }) }
})
function Set-Livre([bool]$Sim) { $lingua.Enabled = $memoria.Enabled = $video.Enabled = $onde.Enabled = $livres.Enabled = $lista.Enabled = $pasta.Enabled = $mudar.Enabled = $acao.Enabled = $tirar.Enabled = $ajudar.Enabled = $Sim }
function Stop-Motor {
    # O motor e o que ele abriu (download, extração) fazem parte desta instalação.
    if ($script:motor -and -not $script:motor.HasExited) { Start-Process "$env:SystemRoot\System32\taskkill.exe" "/PID $($script:motor.Id) /T /F" -WindowStyle Hidden -Wait }
    $relogio.Stop()
}
function Restore-Conversa {
    # A conversa que estava aberta foi fechada para a troca: volta agora, na versão que ficou.
    if (-not $script:conversaAberta -or (Test-PelaMetade) -or -not (Test-Path -LiteralPath (Join-Path $pasta.Text 'app\abrir.ps1'))) { return }
    $script:conversaAberta = $false
    $j.TopMost = $true   # a conversa abre por trás, e o resultado continua à vista
    Start-Process $PowerShellExe "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$($pasta.Text.TrimEnd('\'))\app\abrir.ps1`"" -WorkingDirectory $env:SystemRoot -WindowStyle Hidden
}
function Start-Instalacao {
    if (Get-NavegadorConversa $pasta.Text) { $script:conversaAberta = $true }
    Remove-Item -LiteralPath $andamento -ErrorAction SilentlyContinue
    Set-Livre $false
    $barra.Value = 0
    $fala.Text = T 'janela.comecando'
    $script:comeco = Get-Date
    if ($atualizar) { $script:momento = 'inicio'; Update-Textos }
    $como = @($(if ($atualizar) { '-Atualizar' }); '-Modelo'; $script:escolha; '-Ajudar'; $(if ($ajudar.Checked) { 'sim' } else { 'nao' }))
    $script:motor = Start-Oculto $PowerShellExe (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'instalar.ps1'), '-Pasta', $pasta.Text, '-Progresso', $andamento, '-Lingua', $Idioma) + $como) $env:SystemRoot
    $relogio.Start()
}
$relogio = New-Object Windows.Forms.Timer -Property @{ Interval = 500 }
$relogio.Add_Tick({
    $acabou = $script:motor.HasExited   # antes de ler, para não perder a última notícia
    $a = Read-Json $andamento
    if ($a) {
        $barra.Value = [int](1000 * [math]::Min(1.0, [double]$a.geral))
        $tempo = (Get-Date) - $script:comeco
        $min, $s = [math]::Floor($tempo.TotalMinutes), $tempo.Seconds
        $fala.Text = (T 'janela.etapa' $a.etapa $a.etapas $a.texto) + "`n" + $(if ($a.total) { T 'janela.mb_tempo' ([math]::Round($a.feito)) ([math]::Round($a.total)) $min $s } else { T 'janela.tempo' $min $s })
    }
    if (-not $acabou) { return }
    $relogio.Stop()
    if ($script:motor.ExitCode -eq 0) {
        $barra.Value = 1000
        $script:momento = 'feito'; $script:feito = $true; $script:medido = $a.resultado
        $acao.Enabled = $lingua.Enabled = $true
        Update-Textos
        Restore-Conversa
        return
    }
    # A janela nunca fecha por causa de um erro: mostra o motivo e oferece tentar de novo ali mesmo.
    $script:momento = 'parou'
    Update-Textos
    $motivo = if ($a.erro) { $a.erro } elseif ($a) { T 'erro.inesperado_simples' } else { (T 'janela.nao_comecou') + ' ' + (T 'erro.inesperado_simples') }
    if ($atualizar) {
        # Sem segunda janela: o motivo e o que ficou no lugar aparecem aqui mesmo.
        $fala.Text = $motivo + "`n`n" + (T $(if (Test-PelaMetade) { 'atualizar.nao_voltou' } else { 'atualizar.voltou' }))
        $acao.Enabled = $true; $barra.Value = 0
        return
    }
    if (Test-Instalacao $pasta.Text) { $motivo += "`n`n" + (T $(if ($a.voltou) { 'atualizar.voltou' } else { 'janela.erro_guardado' })) }
    if ((Show-Caixa $motivo @((T 'botao.tentar'), (T 'botao.voltar')) 0 -Dono $j -Aviso) -eq 0) { Start-Instalacao } else { Set-Livre $true }
})
$acao.Add_Click({
    if ($script:feito) {
        Start-Painel $pasta.Text.TrimEnd('\')   # a conversa só abre depois de escolher e salvar as funções
        $j.Close(); return
    }
    # A troca de modelo pode ter sido o motivo da falha (falta de espaço, por exemplo): volta à escolha.
    if ($atualizar -and $script:momento -eq 'parou' -and $script:escolha -ne $modeloAtual) { $memoria.Enabled = $video.Enabled = $onde.Enabled = $livres.Enabled = $lista.Enabled = $ajudar.Enabled = $true; $script:momento = 'escolher'; Update-Textos; return }
    Start-Instalacao
})
$sair.Add_Click({ $j.Close() })
$limpeza = New-Object Windows.Forms.Timer -Property @{ Interval = 500 }
$limpeza.Add_Tick({
    if (-not $script:apagador.HasExited) { return }
    $limpeza.Stop()
    $certo = $script:apagador.ExitCode -eq 0
    $script:apagador, $aviso = $null, "$($script:apagador.Saida.Result)$($script:apagador.Erro.Result)".Trim()
    $barra.Style = 'Blocks'; $barra.Value = 0
    if ($certo) {
        # Desinstalou: um OK e a janela fecha, sem oferecer instalar de novo.
        $fala.Text = ''
        [void](Show-Caixa $aviso -Dono $j)
        $j.Close(); return
    }
    Set-Livre $true; $sair.Enabled = $true; $script:momento = 'inicio'; Update-Textos
    if (-not $aviso) { $aviso = T 'erro.inesperado_simples' }
    [void](Show-Caixa $aviso -Dono $j -Aviso)
})
$tirar.Add_Click({
    $r = Show-PerguntaApagar $pasta.Text
    if (-not $r) { return }
    Set-Livre $false; $sair.Enabled = $false
    $barra.Style = 'Marquee'; $fala.Text = T 'janela.desinstalando'
    $script:motor = $null
    $script:apagador = Start-Oculto $PowerShellExe (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'desinstalar.ps1'), '-Pasta', $pasta.Text, '-SemPergunta', '-Lingua', $Idioma, $(if ($r -eq 'tudo') { '-Tudo' })) | Where-Object { $_ }) $env:SystemRoot
    $limpeza.Start()
})
$j.Add_FormClosing({
    param($o, $e)
    if ($script:apagador) { $e.Cancel = $true; return }   # apagar pela metade seria pior
    if ($script:motor -and -not $script:motor.HasExited) {
        if ((Show-Caixa (T $(if ($atualizar) { 'atualizar.perguntar_parar' } else { 'janela.perguntar_parar' })) @((T 'botao.parar'), (T 'botao.continuar')) 1 -Dono $j) -ne 0) { $e.Cancel = $true; return }
        # Pode ter terminado enquanto a pergunta estava aberta: aí não há o que parar.
        if (-not $script:motor.HasExited) {
            Stop-Motor
            if (Test-PelaMetade) {
                # Uma troca pela metade não pode ficar: a versão anterior volta antes de a janela fechar.
                $sair.Enabled = $false; $fala.Text = T 'atualizar.voltando'; $barra.Style = 'Marquee'; $j.Refresh()
                $script:apagador = Start-Oculto $PowerShellExe @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'instalar.ps1'), '-Pasta', $pasta.Text, '-Desfazer', '-Lingua', $Idioma) $env:SystemRoot
                while (-not $script:apagador.WaitForExit(100)) { [Windows.Forms.Application]::DoEvents() }   # a janela continua viva e não fecha
                $script:apagador = $null
            }
        }
    }
    # Numa atualização já existem conversas: aí nunca oferecemos apagar.
    $temConversas = $atualizar -or [IO.File]::Exists("$($pasta.Text)\dados\openwebui\webui.db")
    if ($script:motor -and -not $script:feito -and -not $temConversas -and (Test-Instalacao $pasta.Text)) {
        if ((Show-Caixa (T 'janela.perguntar_apagar') @((T 'botao.apagar'), (T 'botao.guardar')) 1 -Dono $j) -eq 0) {
            & $PowerShellExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'desinstalar.ps1') -Pasta $pasta.Text -SemPergunta -Lingua $Idioma | Out-Null
            if ($LASTEXITCODE) { [void](Show-Caixa (T 'janela.nao_apagou' $pasta.Text) -Dono $j -Aviso) }
        }
    }
    Remove-Item -LiteralPath $andamento, "$andamento.tmp" -ErrorAction SilentlyContinue
    Restore-Conversa   # falhou ou foi cancelada: a conversa também volta, na versão anterior
})
[void]$j.ShowDialog()
