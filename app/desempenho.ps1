# Mostra a velocidade da IA e as peças do computador em um quadro limpo, bom para copiar e publicar. Nada é enviado por aqui: quem publica é a pessoa.
. (Join-Path $PSScriptRoot 'comum.ps1')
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
    # Cada peça que não puder ser lida fica de fora, sem derrubar as outras.
    try {
        # As placas que estão no computador agora. As virtuais, de tela remota, não ficam em PCI.
        $registro = @(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue)
        $placas = foreach ($v in Get-CimInstance Win32_VideoController | Where-Object { $_.PNPDeviceID -like 'PCI\*' }) {
            $m = ($registro | Where-Object { $_.DriverDesc -eq $v.Name } | Select-Object -First 1).'HardwareInformation.qwMemorySize'
            $driver = $v.DriverVersion
            if ($v.Name -match 'NVIDIA' -and ($driver -replace '\.') -match '(\d{3})(\d\d)$') { $driver = "$($Matches[1]).$($Matches[2])" }   # como a NVIDIA o chama
            $gb = if ($m -is [long] -or $m -is [uint64]) { [math]::Round($m / 1GB) } else { 0 }
            [pscustomobject]@{ Gb = $gb; Texto = "$($v.Name)$(if ($gb) { ", $gb GB" }), driver $driver" }
        }
        $placas | Sort-Object Gb -Descending | Select-Object -First 2 | ForEach-Object { , @((T 'desemp.placa'), $_.Texto) }
    } catch {}
    try {
        $p = @(Get-CimInstance Win32_Processor)
        $nome = ($p[0].Name -replace '\((R|TM)\)' -replace '\s+CPU\b|\s+@.*' -replace '\s+', ' ').Trim()
        , @((T 'desemp.processador'), "$nome, $(T 'desemp.nucleos' ($p | Measure-Object NumberOfCores -Sum).Sum ($p | Measure-Object NumberOfLogicalProcessors -Sum).Sum)")
    } catch {}
    try {
        $mhz = (Get-CimInstance Win32_PhysicalMemory | Measure-Object ConfiguredClockSpeed -Minimum).Minimum
        , @((T 'desemp.memoria'), "$((Get-Maquina).Ram) GB$(if ($mhz) { ", $mhz MHz" })")
    } catch {}
    try { $s = Get-CimInstance Win32_OperatingSystem; , @('Windows', "$($s.Caption -replace '^Microsoft Windows ') ($($s.BuildNumber))") } catch {}
}

$versao = (Read-Json (Join-Path $PSScriptRoot 'versoes.json')).produto
$j = New-Object Windows.Forms.Form -Property @{ Text = "$NomeProduto - $(T 'desemp.titulo')"; ClientSize = '640,584'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; Font = (New-Object Drawing.Font 'Segoe UI', 10); BackColor = 'White'; Icon = (Get-Icone) }
$quadro = New-Object Windows.Forms.Panel -Property @{ Location = '0,0'; Size = '640,464'; BackColor = 'White' }
$j.Controls.Add($quadro)
function Add-Peca($Onde, $Tipo, $Propriedades) { $o = New-Object "Windows.Forms.$Tipo" -Property $Propriedades; $Onde.Controls.Add($o); $o }
[void](Add-Peca $quadro PictureBox @{ Location = '24,20'; Size = '32,32'; SizeMode = 'Zoom'; Image = (New-Object Drawing.Icon (Get-Icone), 32, 32).ToBitmap() })
[void](Add-Peca $quadro Label @{ Text = "$NomeProduto $versao"; Location = '64,20'; Size = '550,32'; TextAlign = 'MiddleLeft'; Font = (New-Object Drawing.Font 'Segoe UI', 13, ([Drawing.FontStyle]::Bold)) })
$numero = Add-Peca $quadro Label @{ Text = '...'; Location = '16,60'; Size = '608,84'; TextAlign = 'MiddleLeft'; ForeColor = 'SteelBlue'; Font = (New-Object Drawing.Font 'Segoe UI', 44, ([Drawing.FontStyle]::Bold)) }
$unidade = Add-Peca $quadro Label @{ Location = '24,146'; Size = '600,44'; ForeColor = 'DimGray'; Font = (New-Object Drawing.Font 'Segoe UI', 11) }
$linhas = Add-Peca $quadro Panel @{ Location = '24,196'; Size = '592,236' }
[void](Add-Peca $quadro Label @{ Text = 'github.com/rubentrancoso/pangloss'; Location = '24,436'; Size = '592,20'; ForeColor = 'Gray'; Font = (New-Object Drawing.Font 'Segoe UI', 8.5) })
$fala = Add-Peca $j Label @{ Text = (T 'desemp.conferindo'); Location = '24,474'; Size = '592,44'; ForeColor = 'DimGray' }
$medir = Add-Peca $j Button @{ Text = (T 'desemp.medir'); Location = '24,526'; Size = '189,38'; Enabled = $false }
$copiar = Add-Peca $j Button @{ Text = (T 'desemp.copiar'); Location = '225,526'; Size = '190,38'; Enabled = $false }
$mostrar = Add-Peca $j Button @{ Text = (T 'desemp.compartilhar'); Location = '427,526'; Size = '189,38'; Enabled = $false }

function Show-Numeros($D) {
    $mede = [bool]$D.resposta
    $numero.Text = $(if ($mede) { $D.resposta } else { '-' })
    $unidade.Text = $(if ($mede) { "$(T 'desemp.unidade'), $($D.onde)" } else { T 'desemp.sem' })
    $milhar = { param($n) ([long]$n).ToString('N0', [Globalization.CultureInfo]::GetCultureInfo(@{ pt = 'pt-BR'; en = 'en-US'; de = 'de-DE' }[$Idioma])) }
    $tudo = @(, @((T 'desemp.modelo'), $D.modelo))
    if ($mede) { $tudo += , @((T 'desemp.leitura'), "$($D.leitura) tokens/s") }
    $tudo += , @((T 'desemp.contexto'), "$(& $milhar $D.contexto) tokens")
    $tudo += $script:pecas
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
$mostrar.Add_Click({ if (Copy-Quadro) { $fala.Text = T 'desemp.compartilhado'; Start-Process "$Comunidade/new?category=speed-results" } })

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
