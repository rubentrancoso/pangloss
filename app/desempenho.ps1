# Mostra a velocidade da IA e as peças do computador em um quadro limpo, bom para copiar e publicar. Quem compartilha é a pessoa; com a permissão dela, cada medição nova também é enviada (enviar.ps1).
. (Join-Path $PSScriptRoot 'comum.ps1')
. (Join-Path $PSScriptRoot 'medidas.ps1')
. (Join-Path $PSScriptRoot 'compartilhar.ps1')
Initialize-Janelas
$Raiz = Split-Path $PSScriptRoot
Set-Idioma '' $Raiz
$primeiro = $false
$unico = New-Object Threading.Mutex $true, ((Get-NomeBandeja $Raiz) + ' desempenho'), ([ref]$primeiro)
if (-not $primeiro) {
    $outro = Get-ProcessosDaPasta $Raiz | Where-Object { $_.CommandLine -like '*\desempenho.ps1*' -and $_.ProcessId -ne $PID } | Select-Object -First 1
    if ($outro) { [void](New-Object -ComObject WScript.Shell).AppActivate([int]$outro.ProcessId) }
    exit 0
}

$versao = (Read-Json (Join-Path $PSScriptRoot 'versoes.json')).produto
$j = New-Object Windows.Forms.Form -Property @{ Text = "$NomeProduto - $(T 'desemp.titulo')"; ClientSize = '640,636'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; Font = (New-Object Drawing.Font 'Segoe UI', 10); BackColor = 'White'; Icon = (Get-Icone) }
$quadro = New-Object Windows.Forms.Panel -Property @{ Location = '0,0'; Size = '640,516'; BackColor = 'White' }
$j.Controls.Add($quadro)
function Add-Peca($Onde, $Tipo, $Propriedades) { $o = New-Object "Windows.Forms.$Tipo" -Property $Propriedades; $Onde.Controls.Add($o); $o }
[void](Add-Peca $quadro PictureBox @{ Location = '24,20'; Size = '32,32'; SizeMode = 'Zoom'; Image = (New-Object Drawing.Icon (Get-Icone), 32, 32).ToBitmap() })
[void](Add-Peca $quadro Label @{ Text = "$NomeProduto $versao"; Location = '64,20'; Size = '550,32'; TextAlign = 'MiddleLeft'; Font = (New-Object Drawing.Font 'Segoe UI', 13, ([Drawing.FontStyle]::Bold)) })
$numero = Add-Peca $quadro Label @{ Text = '...'; Location = '16,60'; Size = '608,84'; TextAlign = 'MiddleLeft'; ForeColor = 'SteelBlue'; Font = (New-Object Drawing.Font 'Segoe UI', 44, ([Drawing.FontStyle]::Bold)) }
$unidade = Add-Peca $quadro Label @{ Location = '24,146'; Size = '600,44'; ForeColor = 'DimGray'; Font = (New-Object Drawing.Font 'Segoe UI', 11) }
$linhas = Add-Peca $quadro Panel @{ Location = '24,196'; Size = '592,286' }
[void](Add-Peca $quadro Label @{ Text = 'github.com/rubentrancoso/pangloss'; Location = '24,488'; Size = '592,20'; ForeColor = 'Gray'; Font = (New-Object Drawing.Font 'Segoe UI', 8.5) })
$fala = Add-Peca $j Label @{ Text = (T 'desemp.conferindo'); Location = '24,526'; Size = '592,44'; ForeColor = 'DimGray' }
$medir = Add-Peca $j Button @{ Text = (T 'desemp.medir'); Location = '24,578'; Size = '189,38'; Enabled = $false }
$copiar = Add-Peca $j Button @{ Text = (T 'desemp.copiar'); Location = '225,578'; Size = '190,38'; Enabled = $false }
$mostrar = Add-Peca $j Button @{ Text = (T 'desemp.compartilhar'); Location = '427,578'; Size = '189,38'; Enabled = $false }

function Show-Numeros($D) {
    $mede = [bool]$D.resposta
    $numero.Text = $(if ($mede) { $D.resposta } else { '-' })
    $unidade.Text = $(if ($mede) { "$(T 'desemp.unidade'), $($D.onde)" } else { T 'desemp.sem' })
    $c = $D.cru
    $maquina, $estado = (Get-Condicoes $c)
    $tudo = @(, @((T 'desemp.modelo'), "$($D.modelo)$(if ($c.bits) { ", $($c.bits) bits" })"))
    if ($mede) { $tudo += , @((T 'desemp.leitura'), "$($D.leitura) tokens/s$(if ($c.carga) { ", $(T 'desemp.carregou' $c.carga)" })") }
    $tudo += , @((T 'desemp.contexto'), "$(Format-Milhar $D.contexto) tokens")
    $tudo += $script:pecas
    if ($maquina) { $tudo += , @((T 'desemp.computador'), $maquina) }
    if ($estado) { $tudo += , @((T 'desemp.teste'), $estado) }
    if ($mede) { $tudo += , @((T 'desemp.medido'), $D.em) }
    $linhas.SuspendLayout()
    foreach ($velha in @($linhas.Controls)) { $velha.Dispose() }
    $y = 0
    foreach ($l in $tudo) {
        [void](Add-Peca $linhas Label @{ Text = $l[0]; Location = "0,$y"; Size = '130,24'; ForeColor = 'DimGray' })
        [void](Add-Peca $linhas Label @{ Text = $l[1]; Location = "130,$y"; Size = '462,24'; AutoEllipsis = $true })
        $y += 26
    }
    $linhas.ResumeLayout()
}
function Start-Leitura([string[]]$Lista) {
    $medir.Enabled = $copiar.Enabled = $mostrar.Enabled = $false
    try { $script:tarefa = Start-Servicos $Raiz $Lista } catch { $script:tarefa = $null }
    $relogio.Start()
}
function Start-Medicao { $script:mediu = $true; $fala.Text = T 'desemp.medindo'; Start-Leitura @('desempenho', 'medir') }
$medir.Add_Click({ Start-Medicao })
function Copy-Quadro {
    $foto = New-Object Drawing.Bitmap $quadro.Width, $quadro.Height
    try {
        $quadro.DrawToBitmap($foto, $quadro.ClientRectangle)
        [Windows.Forms.Clipboard]::SetDataObject($foto, $true, 10, 100)
        $true
    } catch { $fala.Text = T 'desemp.nao_copiou'; $false } finally { $foto.Dispose() }
}
$copiar.Add_Click({ if (Copy-Quadro) { $fala.Text = T 'desemp.copiado' } })
$mostrar.Add_Click({
    $link = Show-Compartilhar $j $script:dados
    if ($link) { $fala.Text = T 'desemp.compartilhado'; Start-Process $link }
})

$script:tarefa = $script:dados = $null
$script:mediu = $false
$relogio = New-Object Windows.Forms.Timer -Property @{ Interval = 250 }
$relogio.Add_Tick({
    $p = $script:tarefa
    if ($p -and -not $p.HasExited) { return }
    $relogio.Stop()
    try {
        if (-not $p -or $p.ExitCode) { throw 'falhou' }
        $script:dados = $p.Saida.Result | ConvertFrom-Json
        Show-Numeros $script:dados
        # O que está guardado veio de uma versão antiga ou falta: mede de novo sozinho, uma vez só.
        if (-not $script:mediu -and (Test-Incompleta $script:dados)) { Start-Medicao; return }
        $fala.Text = T $(if ($script:dados.ligada) { 'desemp.explica' } else { 'desemp.desligado' })
        if ($script:mediu -and (Start-Envio $Raiz)) { $fala.Text = T 'desemp.ajudando' }
    } catch { $fala.Text = $(if ($p) { Get-Frase $p } else { T 'erro.inesperado_simples' }) }
    $medir.Enabled = $true
    $copiar.Enabled = [bool]$script:dados
    $mostrar.Enabled = [bool]$script:dados.resposta   # sem medição não há o que mostrar
})
$j.Add_Shown({
    $j.Refresh()
    $script:pecas = @(Get-Pecas)
    Start-Leitura @('desempenho')
})
$j.Add_FormClosing({ if ($script:tarefa -and -not $script:tarefa.HasExited) { $script:tarefa.Kill() } })
[void]$j.ShowDialog()
