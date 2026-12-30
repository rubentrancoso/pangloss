# Mostra o diagnóstico do computador e da última subida, e abre o e-mail já endereçado ao desenvolvedor. Nada é enviado por aqui.
. (Join-Path $PSScriptRoot 'comum.ps1')
Initialize-Janelas
$Raiz = Split-Path $PSScriptRoot
Set-Idioma '' $Raiz
# Um diagnóstico de cada vez: o segundo só traz o primeiro para a frente.
$primeiro = $false
$unico = New-Object Threading.Mutex $true, ((Get-NomeBandeja $Raiz) + ' diagnostico'), ([ref]$primeiro)
if (-not $primeiro) {
    $outro = Get-ProcessosDaPasta $Raiz | Where-Object { $_.CommandLine -like '*\diagnostico.ps1*' -and $_.ProcessId -ne $PID } | Select-Object -First 1
    if ($outro) { [void](New-Object -ComObject WScript.Shell).AppActivate([int]$outro.ProcessId) }
    exit 0
}

function Get-Resumo {
    # Em inglês, como o resto do diagnóstico. Cada parte que falhar fica de fora, sem derrubar as outras.
    try { $s = Get-CimInstance Win32_OperatingSystem; "Windows: $($s.Caption.Trim()) $($s.Version)" } catch {}
    try { "Processor: $((Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim())" } catch {}
    try { "Memory: $((Get-Maquina).Ram) GB, $([math]::Round($s.FreePhysicalMemory / 1MB)) GB free" } catch {}
    try {
        # Pelo registro do Windows, porque o caminho habitual (Win32_VideoController) não passa de 4 GB de memória.
        $placas = foreach ($v in Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue) {
            $m = $v.'HardwareInformation.qwMemorySize'
            if ($v.DriverDesc) { "Graphics: $($v.DriverDesc), $(if ($m -is [long] -or $m -is [uint64]) { "$([math]::Round($m / 1GB)) GB, " })driver $($v.DriverVersion)" }
        }
        $placas | Select-Object -Unique
    } catch {}
}
function Hide-Pessoal([string]$Texto) {
    # Para quando o servicos.py, que limpa o próprio texto, nem conseguiu rodar.
    foreach ($par in @(@($Raiz, '<pangloss>'), @($env:USERPROFILE, '<home>'), @($env:USERNAME, '<user>'), @($env:COMPUTERNAME, '<computer>'))) {
        if ($par[0]) { $Texto = $Texto -replace [regex]::Escape($par[0]), $par[1] }
    }
    $Texto = $Texto -replace '(?i)[a-z]:[\\/]+users[\\/]+[^\\/\r\n"'']+', '<home>'
    $Texto = $Texto -replace '<home>[\\/]+(?!AppData)[^"''\r\n]*', '<home>\...'
    $Texto -replace '[\w.+-]+@[\w-]+\.[\w.-]+', '<e-mail>'
}
function Get-SemServicos([string]$Motivo) {
    "Pangloss $versao, $Idioma"
    'servicos.py did not run: ' + (Hide-Pessoal $Motivo.Trim())
    foreach ($a in 'servicos.log', 'instalacao.log') {
        $c = Join-Path $Raiz "registro\$a"
        if (Test-Path -LiteralPath $c) { ''; "[$a]"; Get-Content -LiteralPath $c -Tail 12 -Encoding UTF8 | ForEach-Object { Hide-Pessoal $_ } }
    }
}
function Get-Endereco([string]$Inicio, [string]$Corpo) {
    # O Windows recusa endereços com mais de 2083 letras. O que não couber vai para a área de transferência, para a pessoa colar.
    $limite = 2000 - $Inicio.Length
    if ([Uri]::EscapeDataString($Corpo).Length -le $limite) { return [pscustomobject]@{ Url = $Inicio + [Uri]::EscapeDataString($Corpo); Resto = '' } }
    $colar = "`r`n" + (T 'diag.colar') + "`r`n"
    $limite -= [Uri]::EscapeDataString($colar).Length
    $cabe = ''
    foreach ($linha in $Corpo -split "`r`n") {
        if ([Uri]::EscapeDataString($cabe + $linha + "`r`n").Length -gt $limite) { break }
        $cabe += $linha + "`r`n"
    }
    [pscustomobject]@{ Url = $Inicio + [Uri]::EscapeDataString($cabe + $colar); Resto = $Corpo.Substring($cabe.Length) }
}
function Copy-Texto([string]$Texto) {
    # Outro programa pode estar usando a área de transferência neste instante: tenta por um segundo.
    try { [Windows.Forms.Clipboard]::SetDataObject($Texto, $true, 10, 100); $true } catch { $false }
}
function Open-Email([string]$Inicio) {
    $e = Get-Endereco $Inicio $texto.Text
    if ($e.Resto) { [void](Copy-Texto $e.Resto) }
    try { Start-Process $e.Url } catch { [void](Show-Caixa (T 'diag.sem_programa') -Dono $j -Aviso); return }
    $fala.Text = T $(if ($e.Resto) { 'diag.aberto_colar' } else { 'diag.aberto' })
}

$versao = (Read-Json (Join-Path $PSScriptRoot 'versoes.json')).produto
$assunto = [Uri]::EscapeDataString((T 'diag.assunto' $versao))
$j = New-Object Windows.Forms.Form -Property @{ Text = "$NomeProduto - $(T 'diag.titulo')"; ClientSize = '680,560'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; Font = (New-Object Drawing.Font 'Segoe UI', 10); BackColor = 'White'; Icon = (Get-Icone) }
function Add-Peca($Tipo, $Propriedades) { $o = New-Object "Windows.Forms.$Tipo" -Property $Propriedades; $j.Controls.Add($o); $o }
$explica = Add-Peca Label @{ Text = (T 'diag.preparando'); Location = '20,14'; Size = '640,64' }
$texto = Add-Peca TextBox @{ Location = '20,84'; Size = '640,370'; Text = (T 'diag.quando'); Multiline = $true; ScrollBars = 'Vertical'; ReadOnly = $true; BackColor = 'White'; Font = (New-Object Drawing.Font 'Consolas', 9) }
$programa = Add-Peca Button @{ Text = (T 'diag.programa'); Location = '20,466'; Size = '270,38'; Enabled = $false }
$gmail = Add-Peca Button @{ Text = (T 'diag.gmail'); Location = '300,466'; Size = '180,38'; Enabled = $false }
$copiar = Add-Peca Button @{ Text = (T 'diag.copiar'); Location = '490,466'; Size = '170,38'; Enabled = $false }
$fala = Add-Peca Label @{ Location = '20,512'; Size = '640,42'; ForeColor = 'DimGray' }
$programa.Add_Click({ Open-Email "mailto:${EmailContato}?subject=$assunto&body=" })
$gmail.Add_Click({ Open-Email "https://mail.google.com/mail/?view=cm&fs=1&to=$([Uri]::EscapeDataString($EmailContato))&su=$assunto&body=" })
$copiar.Add_Click({ if (Copy-Texto $texto.Text) { $fala.Text = T 'diag.copiado' $EmailContato } })

$script:tarefa = $null
$relogio = New-Object Windows.Forms.Timer -Property @{ Interval = 250 }
$relogio.Add_Tick({
    if ($script:tarefa -and -not $script:tarefa.HasExited) { return }
    $relogio.Stop()
    $p = $script:tarefa
    $servicos = if ($p -and -not $p.ExitCode) { $p.Saida.Result.Trim() -split "`r?`n" } else { Get-SemServicos $(if ($p) { $p.Erro.Result } else { $script:motivo }) }
    # O que mais importa vem antes: é a parte que sempre cabe no e-mail.
    $quebra = [array]::IndexOf(@($servicos), '')
    if ($quebra -lt 0) { $quebra = @($servicos).Count }
    $linhas = @((T 'diag.oque'), '', '') + @($servicos | Select-Object -First $quebra) + @(Get-Resumo) + @($servicos | Select-Object -Skip $quebra)
    $texto.Text = $linhas -join "`r`n"
    $explica.Text = T 'diag.explica'
    $texto.ReadOnly = $false
    $programa.Enabled = $gmail.Enabled = $copiar.Enabled = $true
    $texto.Select((T 'diag.oque').Length + 2, 0); [void]$texto.Focus()
})
$j.Add_Shown({
    try { $script:tarefa = Start-Servicos $Raiz @('diagnostico') } catch { $script:motivo = $_.Exception.Message }
    $relogio.Start()
})
$j.Add_FormClosing({ if ($script:tarefa -and -not $script:tarefa.HasExited) { $script:tarefa.Kill() } })
[void]$j.ShowDialog()
