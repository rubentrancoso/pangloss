# Mostra a velocidade da IA e as peças do computador em um quadro limpo, bom para copiar e publicar. Nada é enviado por aqui: quem publica é a pessoa.
. (Join-Path $PSScriptRoot 'comum.ps1')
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

function Get-Pecas {
    # Cada peça que não puder ser lida fica de fora, sem derrubar as outras. $script:peca guarda os mesmos dados soltos, para compartilhar.
    $script:peca = @{}
    try {
        # As placas que estão no computador agora. As virtuais, de tela remota, não ficam em PCI.
        $registro = @(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue)
        $placas = foreach ($v in Get-CimInstance Win32_VideoController | Where-Object { $_.PNPDeviceID -like 'PCI\*' }) {
            $m = ($registro | Where-Object { $_.DriverDesc -eq $v.Name } | Select-Object -First 1).'HardwareInformation.qwMemorySize'
            $driver = $v.DriverVersion
            if ($v.Name -match 'NVIDIA' -and ($driver -replace '\.') -match '(\d{3})(\d\d)$') { $driver = "$($Matches[1]).$($Matches[2])" }   # como a NVIDIA o chama
            $gb = if ($m -is [long] -or $m -is [uint64]) { [math]::Round($m / 1GB) } else { 0 }
            [pscustomobject]@{ Nome = $v.Name; Gb = $gb; Texto = "$($v.Name)$(if ($gb) { ", $gb GB" }), driver $driver" }
        }
        $placas = @($placas | Sort-Object Gb -Descending)
        if ($placas) { $script:peca.placa = $placas[0].Nome; $script:peca.placaGb = $(if ($placas[0].Gb) { $placas[0].Gb }) }
        $placas | Select-Object -First 2 | ForEach-Object { , @((T 'desemp.placa'), $_.Texto) }
    } catch {}
    try {
        $p = @(Get-CimInstance Win32_Processor)
        $nome = ($p[0].Name -replace '\((R|TM)\)' -replace '\s+CPU\b|\s+@.*' -replace '\s+', ' ').Trim()
        $script:peca.processador = $nome
        , @((T 'desemp.processador'), "$nome, $(T 'desemp.nucleos' ($p | Measure-Object NumberOfCores -Sum).Sum ($p | Measure-Object NumberOfLogicalProcessors -Sum).Sum)")
    } catch {}
    try {
        $pentes = @(Get-CimInstance Win32_PhysicalMemory)
        $mhz = ($pentes | Measure-Object ConfiguredClockSpeed -Minimum).Minimum
        $tipo = @{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 27 = 'LPDDR'; 28 = 'LPDDR2'; 29 = 'LPDDR3'; 30 = 'LPDDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }[[int]$pentes[0].SMBIOSMemoryType]
        $soltos = @($pentes | Where-Object { $_.FormFactor -in 8, 12 }).Count   # a soldada na placa-mãe não tem pentes para contar
        $script:peca.ram, $script:peca.ramTipo, $script:peca.ramMhz, $script:peca.ramPentes = (Get-Maquina).Ram, $tipo, $mhz, $(if ($soltos) { $soltos })
        $partes = @("$($script:peca.ram) GB$(if ($tipo) { " $tipo" })") + $(if ($mhz) { "$mhz MHz" }) + $(if ($soltos -eq 1) { T 'desemp.pente' } elseif ($soltos) { T 'desemp.pentes' $soltos })
        $script:peca.ramTexto = @($partes | Where-Object { $_ }) -join ', '
        , @((T 'desemp.memoria'), $script:peca.ramTexto)
    } catch {}
    try { $script:peca.notebook = (Get-CimInstance Win32_ComputerSystem).PCSystemType -eq 2 } catch {}
    try { $s = Get-CimInstance Win32_OperatingSystem; $script:peca.windows = "$($s.Caption -replace '^Microsoft ') ($($s.BuildNumber))"; , @('Windows', "$($s.Caption -replace '^Microsoft Windows ') ($($s.BuildNumber))") } catch {}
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

function Get-Condicoes($Cru) {
    # O computador e como a placa estava durante o teste. Vazio no que não deu para saber.
    $partes = @()
    if ($null -ne $script:peca.notebook) { $partes += T $(if ($script:peca.notebook) { 'desemp.notebook' } else { 'desemp.mesa' }) }
    if ($null -ne $Cru.bateria) { $partes += T $(if ($Cru.bateria) { 'desemp.bateria' } elseif ($Cru.economia) { 'desemp.economia' } else { 'desemp.tomada' }) }
    $partes -join ', '
    $partes = @()
    if ($Cru.temperatura) { $partes += "$([math]::Round($Cru.temperatura)) °C" }
    if ($Cru.watts) { $partes += T 'desemp.limite' ([math]::Round($Cru.watts)) }
    if ($Cru.freio) { $partes += T 'desemp.freou' }
    $partes -join ', '
}
function Format-Milhar($N) { ([long]$N).ToString('N0', $Cultura) }
function Get-Linhas($D) {
    # O que pode ir para a tabela pública, os mesmos números da janela. O que não foi medido não aparece aqui e vai como "not available".
    $c, $p = $D.cru, $script:peca
    $maquina, $estado = (Get-Condicoes $c)
    $simNao = { param($x) if ($null -ne $x) { if ($x) { 'yes' } else { 'no' } } }
    $nova = { param($Rotulo, $Texto, $Valores) if ($Texto) { @{ Rotulo = $Rotulo; Texto = $Texto; Valores = $Valores } } }
    $versao = (Read-Json (Join-Path $PSScriptRoot 'versoes.json')).produto
    & $nova (T 'desemp.modelo') "$($D.modelo)$(if ($c.bits) { ", $($c.bits) bits" })" @{ modelo = $D.modelo; bits = $c.bits }
    & $nova (T 'compart.resposta') "$($D.resposta) tokens/s" @{ resposta = $c.resposta }
    & $nova (T 'desemp.leitura') "$($D.leitura) tokens/s" @{ leitura = $c.leitura }
    & $nova (T 'desemp.contexto') "$(Format-Milhar $D.contexto) tokens, $($c.parte)% $(T 'compart.naplaca')" @{ contexto = $D.contexto; parte = $c.parte }
    & $nova (T 'compart.carga') $(if ($c.carga) { ([double]$c.carga).ToString('0.0', $Cultura) + ' s' }) @{ carga = $c.carga }
    & $nova (T 'desemp.placa') $(if ($p.placa) { "$($p.placa)$(if ($p.placaGb) { ", $($p.placaGb) GB" })" }) @{ placa = $p.placa; placaGb = $p.placaGb }
    & $nova (T 'desemp.teste') $estado @{ temperatura = $c.temperatura; watts = $c.watts; freio = (& $simNao $c.freio) }
    & $nova (T 'desemp.processador') $p.processador @{ processador = $p.processador }
    & $nova (T 'desemp.memoria') $p.ramTexto @{ ram = $p.ram; ramTipo = $p.ramTipo; ramMhz = $p.ramMhz; ramPentes = $p.ramPentes }
    & $nova (T 'desemp.computador') $maquina @{
        computador = $(if ($null -ne $p.notebook) { if ($p.notebook) { 'laptop' } else { 'desktop' } })
        energia = $(if ($null -ne $c.bateria) { if ($c.bateria) { 'battery' } elseif ($c.economia) { 'battery saver' } else { 'plugged in' } })
    }
    & $nova 'Windows' $p.windows @{ windows = $p.windows }
    & $nova $NomeProduto $versao @{ versao = $versao }
}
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
$medir.Add_Click({ $fala.Text = T 'desemp.medindo'; Start-Leitura @('desempenho', 'medir') })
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
    $link = Show-Compartilhar $j @(Get-Linhas $script:dados)
    if ($link) { $fala.Text = T 'desemp.compartilhado'; Start-Process $link }
})

$script:tarefa = $script:dados = $null
$relogio = New-Object Windows.Forms.Timer -Property @{ Interval = 250 }
$relogio.Add_Tick({
    $p = $script:tarefa
    if ($p -and -not $p.HasExited) { return }
    $relogio.Stop()
    try {
        if (-not $p -or $p.ExitCode) { throw 'falhou' }
        $script:dados = $p.Saida.Result | ConvertFrom-Json
        Show-Numeros $script:dados
        $fala.Text = T $(if ($script:dados.ligada) { 'desemp.explica' } else { 'desemp.desligado' })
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
