# Mostra o diagnóstico do computador e da última subida, e abre o e-mail já endereçado ao desenvolvedor. Nada é enviado por aqui.
. (Join-Path $PSScriptRoot 'comum.ps1')
. (Join-Path $PSScriptRoot 'medidas.ps1')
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
    $linhas = @((T 'diag.oque'), '', '') + @(Join-Diagnostico @($servicos))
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
