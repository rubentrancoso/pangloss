# As peças do computador, as condições do teste e o resumo do diagnóstico. Usado pelas janelas de desempenho e de diagnóstico e por enviar.ps1.
$SemMedida = 'not available'     # o que este computador não deixou medir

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
function Get-Codigo {
    # Sempre o mesmo neste Windows, para a tabela não repetir o computador nem juntar dois iguais de pessoas diferentes.
    # Vem do número que o Windows sorteia ao ser instalado; dele não se volta a esse número, e nada nele diz quem é a pessoa.
    try {
        $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', 'Registry64')
        $numero = [string]$base.OpenSubKey('SOFTWARE\Microsoft\Cryptography').GetValue('MachineGuid')
        if (-not $numero) { return }
        $sha = [Security.Cryptography.SHA256]::Create()
        -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes('Pangloss|' + $numero.Trim().ToLowerInvariant()))[0..7] | ForEach-Object { $_.ToString('x2') })
    } catch {}
}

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
    $codigo = Get-Codigo
    & $nova (T 'compart.codigo') $(if ($codigo) { T 'compart.codigo_para' $codigo }) @{ codigo = $codigo }
}
function Get-Respostas($D) {
    # Todas as respostas técnicas do formulário: o nome da pergunta e o valor.
    $v = @{}
    foreach ($n in $Perguntas.Keys) { $v[$n] = $SemMedida }
    foreach ($l in @(Get-Linhas $D)) { foreach ($n in $l.Valores.Keys) { if ("$($l.Valores[$n])") { $v[$n] = $l.Valores[$n] } } }
    $v
}
function Test-Incompleta($D) {
    # Medições feitas por versões antigas não guardavam o tempo de carregar nem como o computador estava.
    $D.ligada -and (-not $D.resposta -or $null -eq $D.cru.bateria -or -not $D.cru.carga)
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
function Join-Diagnostico([string[]]$Servicos) {
    # O que mais importa vem antes: é a parte que sempre cabe no e-mail.
    $quebra = [array]::IndexOf($Servicos, '')
    if ($quebra -lt 0) { $quebra = $Servicos.Count }
    @($Servicos | Select-Object -First $quebra) + @(Get-Resumo) + @($Servicos | Select-Object -Skip $quebra)
}
