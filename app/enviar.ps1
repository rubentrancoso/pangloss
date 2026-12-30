# Envia a medição de velocidade e o diagnóstico, só com a permissão da pessoa ("ajudar" em config.json). Roda escondido, no máximo uma vez por dia.
# A medição vai para o formulário da tabela pública. O diagnóstico vai para um formulário que só o desenvolvedor lê.
# Nada aqui pode atrapalhar quem está usando: o que falhar fica anotado em registro\envio.log e é tentado na próxima vez.
param([switch]$Mostrar)   # só para testes: escreve o que seria enviado e não envia nada
. (Join-Path $PSScriptRoot 'comum.ps1')
. (Join-Path $PSScriptRoot 'medidas.ps1')
. (Join-Path $PSScriptRoot 'compartilhar.ps1')
$Raiz = Split-Path $PSScriptRoot
Set-Idioma '' $Raiz
$ProgressPreference = 'SilentlyContinue'
$Relatorio = 'https://docs.google.com/forms/d/e/1FAIpQLSf75UOhRbjss5QCz_-r0i-EbemvnXDN6IqZGfhrUGiRveP1Dg/formResponse'
$PerguntaRelatorio = 1441690479
$feito = Join-Path $Raiz 'dados\enviado.json'

function Add-Nota([string]$Texto) { try { Add-Content -LiteralPath (Join-Path $Raiz 'registro\envio.log') -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm') $Texto" -Encoding UTF8 } catch {} }
function Test-Permissao { [bool](Read-Json (Join-Path $Raiz 'dados\config.json')).ajudar }
function Read-Servicos([string[]]$Lista) {
    $p = Start-Servicos $Raiz $Lista
    if (-not $p.WaitForExit(600000)) { $p.Kill(); throw "servicos.py ${Lista}: 10 min" }
    if ($p.ExitCode) { throw "servicos.py ${Lista}: $($p.Erro.Result.Trim())" }
    $p.Saida.Result
}
function Send-Formulario([string]$Endereco, [string]$Corpo) {
    # Uma resposta recusada volta com erro 400 e cai no catch de quem chamou.
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    [void](Invoke-WebRequest $Endereco -Method Post -Body $Corpo -ContentType 'application/x-www-form-urlencoded' -UseBasicParsing -TimeoutSec 60)
}

$primeiro = $false
$unico = New-Object Threading.Mutex $true, ((Get-NomeBandeja $Raiz) + ' enviar'), ([ref]$primeiro)
if (-not $primeiro -or -not ($Mostrar -or (Test-Permissao))) { exit 0 }
try {
    $versao = (Read-Json (Join-Path $PSScriptRoot 'versoes.json')).produto
    $d = Read-Servicos @('desempenho') | ConvertFrom-Json
    # De novo antes de um dia só se mudou a versão, o modelo ou o contexto.
    $marca = "$versao|$($d.modelo)|$($d.contexto)"
    $ultimo = Read-Json $feito
    if (-not $Mostrar -and $ultimo.marca -eq $marca -and [datetime]$ultimo.em -gt (Get-Date).AddDays(-1)) { exit 0 }

    if (Test-Incompleta $d) { try { $d = Read-Servicos @('desempenho', 'medir') | ConvertFrom-Json } catch { Add-Nota $_ } }
    [void]@(Get-Pecas)
    $medida = $null
    if ($d.resposta) {
        $medida = Get-Respostas $d
        # Ninguém confere a tela aqui: vai só o país da região escolhida no Windows. A cidade, só pelo botão Compartilhar.
        $medida.pais = $medida.cidade = $NaoInformado
        $codigo = [string](Get-ItemProperty 'HKCU:\Control Panel\International\Geo' -ErrorAction SilentlyContinue).Name
        if ($codigo -and (Get-Cidades).ContainsKey($codigo)) { $medida.pais = "$(Get-NomePais $codigo 'en') ($codigo)" }
    }
    # A velocidade acabou de ser lida: o diagnóstico não precisa medir outra vez.
    $texto = (Join-Diagnostico ((Read-Servicos @('diagnostico', 'sem-medir')).Trim() -split "`r?`n")) -join "`n"
    $blob = ConvertTo-Json @{ formato = 1; versao = $versao; lingua = $Idioma; medida = $medida; diagnostico = $texto.Substring(0, [math]::Min(30000, $texto.Length)) } -Compress   # uma célula da planilha guarda 50 mil letras
    if ($Mostrar) { $blob; exit 0 }

    if (-not (Test-Permissao)) { exit 0 }   # a pessoa pode ter mudado de ideia durante a medição
    Send-Formulario $Relatorio "entry.$PerguntaRelatorio=$([Uri]::EscapeDataString($blob))"
    if ($medida) { Send-Formulario ($Formulario -replace 'viewform$', 'formResponse') (Get-Corpo $medida) }
    Write-Json $feito @{ marca = $marca; em = (Get-Date -Format 's') }
    Add-Nota "sent: report$(if ($medida) { ' and speed' })"
} catch { Add-Nota (Hide-Pessoal "$_") }
