# Tela "Compartilhar" da janela de desempenho: a pessoa confere, informa ou não o lugar e clica em Enviar.
# A posição do computador só é comparada com a lista de cidades, aqui mesmo: não é guardada nem mostrada.
$Formulario = 'https://docs.google.com/forms/d/e/1FAIpQLSdJlAYMJ2OeWef2bPVL5rVdPTj5c65TKrDDz9XEugF_P-NVnQ/formResponse'
$Perguntas = @{
    modelo = 1854148231; resposta = 61809577; leitura = 1635801481; contexto = 1645990422; parte = 913155708; bits = 966986164; carga = 810049622
    placa = 2139269024; placaGb = 1968313718; watts = 1944894410; temperatura = 1923105417; freio = 297883658; processador = 185428774
    ram = 357643645; ramTipo = 1958732945; ramMhz = 2081539104; ramPentes = 705847840; computador = 1565339002; energia = 1350908092
    windows = 1920150094; pais = 1504346603; cidade = 1980073543; versao = 244209961; codigo = 1954423437
}
$NaoInformado = 'not informed'   # país e cidade que a pessoa preferiu não dar; a tabela é pública e em inglês
$Invariante = [Globalization.CultureInfo]::InvariantCulture
Add-Type -Namespace Pangloss -Name Paises -MemberDefinition '[DllImport("icu.dll")] public static extern int uloc_getDisplayCountry([MarshalAs(UnmanagedType.LPStr)] string pais, [MarshalAs(UnmanagedType.LPStr)] string lingua, [MarshalAs(UnmanagedType.LPWStr)] System.Text.StringBuilder nome, int tamanho, ref int erro);'

function Get-NomePais([string]$Codigo, [string]$Lingua) {
    # Os nomes de países em qualquer língua já vêm no Windows. Nos mais antigos, só em inglês.
    try {
        $nome, $erro = (New-Object Text.StringBuilder 120), 0
        [void][Pangloss.Paises]::uloc_getDisplayCountry("_$Codigo", $Lingua, $nome, 120, [ref]$erro)
        if ($erro -le 0 -and $nome.Length) { return $nome.ToString() }
    } catch {}
    try { ([Globalization.RegionInfo]$Codigo).EnglishName } catch { $Codigo }
}

function ConvertTo-Simples([string]$Texto) {
    # "São Paulo" e "sao paulo" são a mesma cidade para quem digita.
    ($Texto.Normalize('FormD') -replace '\p{Mn}').Trim().ToLowerInvariant()
}

function Get-Cidades {
    # País -> linhas dele, ainda por separar: são mais de 30 mil, e só um país é usado de cada vez.
    if (-not $script:Cidades) {
        $script:Cidades = @{}
        foreach ($l in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'cidades.txt'))) {
            if ($l[0] -eq '#') { continue }
            $pais = $l.Substring(0, 2)
            if (-not $script:Cidades.ContainsKey($pais)) { $script:Cidades[$pais] = New-Object Collections.Generic.List[string] }
            $script:Cidades[$pais].Add($l)
        }
    }
    $script:Cidades
}

function Get-PaisEscolhido {
    # O país que a pessoa confirmou em Compartilhar: '' se ela preferiu não informar, nada se ainda não escolheu.
    $l = Read-Json (Join-Path (Split-Path $PSScriptRoot) 'dados\local.json')
    if ($l -and $null -ne $l.pais -and ($l.pais -eq '' -or (Get-Cidades).ContainsKey([string]$l.pais))) { [string]$l.pais }
}

function Get-PaisCerto {
    # Sem ninguém para conferir: a escolha da pessoa ou a localização do Windows. A região do Windows não serve: diz de onde são os formatos, não onde o computador está.
    $escolhido = Get-PaisEscolhido
    if ($null -ne $escolhido) { return $escolhido }
    $permissao = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'
    foreach ($p in $permissao, "$permissao\NonPackaged") { if ((Get-ItemProperty $p -ErrorAction SilentlyContinue).Value -ne 'Allow') { return '' } }   # nunca se pede permissão por aqui
    $vigia = $null
    try {
        Add-Type -AssemblyName System.Device
        $vigia = New-Object System.Device.Location.GeoCoordinateWatcher ([System.Device.Location.GeoPositionAccuracy]::Default)
        $vigia.Start($true)
        $desde = [Diagnostics.Stopwatch]::StartNew()
        while ($desde.Elapsed.TotalSeconds -lt 20 -and $vigia.Permission -ne 'Denied' -and $vigia.Status -ne 'Disabled') {
            $onde = $vigia.Position.Location
            if (-not $onde.IsUnknown -and $onde.HorizontalAccuracy -le 5000) {
                $achada = Find-Cidade $onde.Latitude $onde.Longitude
                if ($achada -and $achada.Nome) { return $achada.Pais }
                return ''
            }
            Start-Sleep -Milliseconds 250
        }
    } catch {} finally { if ($vigia) { try { $vigia.Stop(); $vigia.Dispose() } catch {} } }
    ''
}

function Find-Cidade([double]$Lat, [double]$Lon) {
    # A cidade em que o ponto está. Uma cidade grande alcança mais longe que uma pequena: por isso entra o raio de cada uma.
    $melhor, $menor, $longe = $null, [double]::MaxValue, 0
    $aperto = [math]::Cos($Lat * [math]::PI / 180)
    foreach ($lista in (Get-Cidades).Values) {
        foreach ($l in $lista) {
            $c = $l.Split("`t")
            $y = [double]::Parse($c[2], $Invariante) - $Lat
            if ($y -gt 1 -or $y -lt -1) { continue }
            $x = ([double]::Parse($c[3], $Invariante) - $Lon) * $aperto
            $d = ($x * $x + $y * $y) * 12364   # graus em km, ao quadrado
            $raio = [double]::Parse($c[4], $Invariante)
            if ($d - $raio * $raio -lt $menor) { $menor = $d - $raio * $raio; $melhor = $c; $longe = [math]::Sqrt($d) }
        }
    }
    if ($melhor) { [pscustomobject]@{ Pais = $melhor[0]; Nome = $(if ($longe -le 40) { $melhor[1] }) } }
}

function Get-Corpo($Valores) {
    # As respostas como o formulário as recebe. Valores: nome da pergunta -> texto.
    $partes = foreach ($n in $Valores.Keys) {
        $v = [string]$Valores[$n]
        "entry.$($Perguntas[$n])=$([Uri]::EscapeDataString($v.Substring(0, [math]::Min(60, $v.Length))))"
    }
    $partes -join '&'
}

function Show-Compartilhar($Dono, $Dados) {
    # Dados: a medição que está na janela. Só país e cidade são opcionais.
    # Envia ao clicar em Enviar e devolve se foi enviado. Se falhar, a janela continua aberta para tentar de novo.
    $Linhas = @(Get-Linhas $Dados)
    $alto = 252 + 28 * $Linhas.Count
    $d = New-Object Windows.Forms.Form -Property @{ Text = (T 'compart.titulo'); ClientSize = "640,$alto"; StartPosition = 'CenterParent'; FormBorderStyle = 'FixedDialog'; MaximizeBox = $false; MinimizeBox = $false; ShowInTaskbar = $false; Font = $Dono.Font; BackColor = 'White'; Icon = (Get-Icone) }
    [void](Add-Peca $d Label @{ Text = (T 'compart.explica'); Location = '24,14'; Size = '592,62' })
    $y = 82
    $caixas = @{}
    foreach ($qual in 'pais', 'cidade') {
        [void](Add-Peca $d Label @{ Text = (T "compart.$qual"); Location = "24,$($y + 3)"; Size = '126,24'; ForeColor = 'DimGray' })
        $combo = Add-Peca $d ComboBox @{ Location = "150,$y"; Size = '316,28'; DropDownHeight = 260; AccessibleName = (T "compart.$qual") }
        $sem = Add-Peca $d CheckBox @{ Text = (T 'compart.sem'); Location = "482,$($y + 2)"; Size = '146,24'; AccessibleName = "$(T "compart.$qual"): $(T 'compart.sem')"; Tag = $combo }
        $sem.Add_CheckedChanged({ $this.Tag.Enabled = -not $this.Checked })
        $caixas[$qual] = @{ Combo = $combo; Sem = $sem }
        $y += 34
    }
    $pais, $cidade = $caixas.pais.Combo, $caixas.cidade.Combo
    $semPais, $semCidade = $caixas.pais.Sem, $caixas.cidade.Sem
    $aviso = Add-Peca $d Label @{ Location = '150,152'; Size = '466,40'; ForeColor = 'DimGray'; Font = (New-Object Drawing.Font 'Segoe UI', 9) }
    $y = 196
    foreach ($l in $Linhas) {
        [void](Add-Peca $d Label @{ Text = $l.Rotulo; Location = "24,$($y + 2)"; Size = '126,24'; ForeColor = 'DimGray' })
        [void](Add-Peca $d Label @{ Text = $l.Texto; Location = "150,$($y + 2)"; Size = '466,24'; AutoEllipsis = $true })
        $y += 28
    }
    $abrir = Add-Peca $d Button @{ Text = (T 'compart.enviar'); Location = "406,$($alto - 48)"; Size = '210,36' }
    $desistir = Add-Peca $d Button @{ Text = (T 'botao.cancelar'); Location = "284,$($alto - 48)"; Size = '110,36'; DialogResult = 'Cancel' }
    $d.AcceptButton, $d.CancelButton = $abrir, $desistir

    # ---- País e cidade
    $pais.DropDownStyle = 'DropDownList'
    $pais.DisplayMember = 'Nome'
    $comparar = [StringComparer]::Create($Cultura, $true)
    $paises = [object[]]@((Get-Cidades).Keys | ForEach-Object { [pscustomobject]@{ Codigo = $_; Nome = (Get-NomePais $_ $Idioma) } })
    [array]::Sort([string[]]@($paises.Nome), $paises, $comparar)
    $pais.Items.AddRange($paises)
    $cidade.AutoCompleteMode, $cidade.AutoCompleteSource = 'SuggestAppend', 'CustomSource'
    $e = @{ Nomes = @{}; Mexeu = $false; Sozinho = $false; Vigia = $null; Desde = $null }
    $pais.Add_SelectedIndexChanged({
        $e.Nomes = @{}
        $cidade.Items.Clear()
        $cidade.Text = ''
        $mostra, $procura = (New-Object Collections.Generic.List[string]), (New-Object Collections.Generic.List[string])
        if ($pais.SelectedItem) {
            # Primeiro os nomes principais; os outros ("München", "Munich") só valem onde não tomam o lugar de uma cidade de verdade.
            $linhas = @((Get-Cidades)[$pais.SelectedItem.Codigo] | ForEach-Object { , $_.Split("`t") })
            foreach ($c in $linhas) {
                $s = ConvertTo-Simples $c[1]
                if (-not $e.Nomes.ContainsKey($s)) { $e.Nomes[$s] = $c[1]; $mostra.Add($c[1]); $procura.Add($c[1]); if ($s -ne $c[1].ToLowerInvariant()) { $procura.Add(($c[1].Normalize('FormD') -replace '\p{Mn}')) } }
            }
            foreach ($c in $linhas) {
                if (-not $c[5]) { continue }
                foreach ($o in $c[5].Split('|')) { $s = ConvertTo-Simples $o; if (-not $e.Nomes.ContainsKey($s)) { $e.Nomes[$s] = $c[1]; $procura.Add($o) } }
            }
        }
        $cidade.Items.AddRange($mostra.ToArray())
        $fonte = New-Object Windows.Forms.AutoCompleteStringCollection
        $fonte.AddRange($procura.ToArray())
        $cidade.AutoCompleteCustomSource = $fonte
    })
    $escolherPais = { param($Codigo) $e.Sozinho = $true; $pais.SelectedItem = $paises | Where-Object { $_.Codigo -eq $Codigo } | Select-Object -First 1; $e.Sozinho = $false }
    foreach ($um in $pais, $cidade) { $um.Add_TextChanged({ if (-not $e.Sozinho) { $e.Mexeu = $true } }) }
    $pais.Add_SelectedIndexChanged({ if (-not $e.Sozinho) { $e.Mexeu = $true } })

    $parar = { $espera.Stop(); if ($e.Vigia) { try { $e.Vigia.Stop(); $e.Vigia.Dispose() } catch {}; $e.Vigia = $null } }
    $semPosicao = {
        & $parar
        $aviso.Text = T 'compart.escolha'
        if ($e.Mexeu) { return }
        $antes = Get-PaisEscolhido
        if ($antes) { & $escolherPais $antes }   # sem certeza, fica vazio e a pessoa escolhe
    }
    $espera = New-Object Windows.Forms.Timer -Property @{ Interval = 250 }
    $espera.Add_Tick({
        if ($e.Mexeu) { & $parar; $aviso.Text = T 'compart.escolha'; return }   # a pessoa já está escolhendo: não se mexe mais por ela
        try {
            $onde = $e.Vigia.Position.Location
            if (-not $onde.IsUnknown -and $onde.HorizontalAccuracy -le 5000) {
                $achada = Find-Cidade $onde.Latitude $onde.Longitude
                if (-not $achada -or -not $achada.Nome) { & $semPosicao; return }
                & $parar
                & $escolherPais $achada.Pais
                $e.Sozinho = $true; $cidade.Text = $achada.Nome; $e.Sozinho = $false
                $aviso.Text = T 'compart.achou'
                return
            }
            if ($e.Vigia.Permission -eq 'Denied' -or $e.Vigia.Status -eq 'Disabled' -or $e.Desde.Elapsed.TotalSeconds -gt 12) { & $semPosicao }
        } catch { & $semPosicao }
    })
    $d.Add_Shown({
        $aviso.Text = T 'compart.procurando'
        $d.Refresh()
        try {
            Add-Type -AssemblyName System.Device
            $e.Vigia = New-Object System.Device.Location.GeoCoordinateWatcher ([System.Device.Location.GeoPositionAccuracy]::Default)
            $e.Vigia.Start($false)
            $e.Desde = [Diagnostics.Stopwatch]::StartNew()
            $espera.Start()
        } catch { & $semPosicao }
    })
    $d.Add_FormClosing({
        if ($correio.Enabled -and $_.CloseReason -eq 'UserClosing') { $_.Cancel = $true; return }   # enviando: já não há o que cancelar
        & $parar; $correio.Stop(); if ($e.Carteiro) { $e.Carteiro.CancelAsync(); $e.Carteiro.Dispose() }
    })

    $abrir.Add_Click({
        $v = Get-Respostas $Dados
        $v.pais = $v.cidade = $NaoInformado
        if (-not $semPais.Checked) {
            if (-not $pais.SelectedItem) { [void](Show-Caixa (T 'compart.falta_pais') -Dono $d); $pais.Focus(); return }
            $v.pais = "$(Get-NomePais $pais.SelectedItem.Codigo 'en') ($($pais.SelectedItem.Codigo))"
        }
        if (-not $semCidade.Checked) {
            $nome = $e.Nomes[(ConvertTo-Simples $cidade.Text)]
            if (-not $nome) { [void](Show-Caixa (T 'compart.falta_cidade') -Dono $d); $cidade.Focus(); return }
            $v.cidade = $nome
        }
        try { Write-Json (Join-Path (Split-Path $PSScriptRoot) 'dados\local.json') @{ pais = $(if ($semPais.Checked) { '' } else { $pais.SelectedItem.Codigo }) } } catch {}   # vale para os envios automáticos
        # Em segundo plano, para a janela não travar com a internet lenta.
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            $e.Carteiro = New-Object Net.WebClient
            $e.Carteiro.Headers['Content-Type'] = 'application/x-www-form-urlencoded'
            $e.Carteiro.Headers['User-Agent'] = 'Mozilla/5.0 (Windows NT; Windows NT 10.0) WindowsPowerShell/5.1'   # a mesma do envio automático
            $e.Envio = $e.Carteiro.UploadDataTaskAsync($Formulario, [Text.Encoding]::ASCII.GetBytes((Get-Corpo $v)))
        } catch { $e.Envio = $null }
        & $parar
        $e.Desde = [Diagnostics.Stopwatch]::StartNew()
        $livres.Clear()
        foreach ($um in $pais, $cidade, $semPais, $semCidade, $abrir, $desistir) { if ($um.Enabled) { $livres.Add($um); $um.Enabled = $false } }
        $d.ControlBox = $false   # sem o X; volta se o envio falhar
        $e.Aviso = $aviso.Text
        $aviso.Text = T 'compart.enviando'
        $correio.Start()
    })
    $livres = New-Object Collections.Generic.List[Windows.Forms.Control]
    $correio = New-Object Windows.Forms.Timer -Property @{ Interval = 200 }
    $correio.Add_Tick({
        if ($e.Envio -and -not $e.Envio.IsCompleted -and $e.Desde.Elapsed.TotalSeconds -lt 45) { return }
        $correio.Stop()
        if ($e.Envio -and $e.Envio.Status -eq 'RanToCompletion') { $d.Tag = $true; $d.Close(); return }
        if ($e.Carteiro) { $e.Carteiro.CancelAsync() }
        foreach ($um in $livres) { $um.Enabled = $true }
        $d.ControlBox = $true
        $aviso.Text = $e.Aviso
        [void](Show-Caixa (T 'compart.nao_enviou') -Dono $d -Aviso)
    })
    # Sem país não há de onde escolher a cidade.
    $semPais.Add_CheckedChanged({ if ($semPais.Checked) { $semCidade.Checked = $true }; $semCidade.Enabled = -not $semPais.Checked })
    [void]$d.ShowDialog($Dono)
    $foi = [bool]$d.Tag
    $d.Dispose()
    $foi
}
