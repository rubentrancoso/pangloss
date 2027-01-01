# Gera saida\PanglossSetup.exe com o compilador que já vem no Windows. Não baixa nada.
param([string]$Saida)   # outra pasta para o resultado; é assim que o instalar.ps1 o usa quando não veio de um .exe
$ErrorActionPreference = 'Stop'
$produto = Split-Path $PSScriptRoot
if (-not $Saida) { $Saida = Join-Path $produto 'saida' }
New-Item -ItemType Directory -Force $saida | Out-Null
$exe = Join-Path $saida 'PanglossSetup.exe'
$zip = Join-Path $saida 'app.zip'
Remove-Item -LiteralPath $exe, $zip -Force -ErrorAction SilentlyContinue

# Só arquivos conhecidos entram no pacote: nada de senha, conversa ou configuração pessoal por engano.
$lista = @('abrir.ps1', 'autorizador.py', 'cidades.txt', 'compartilhar.ps1', 'comum.ps1', 'desempenho.ps1', 'desinstalar.ps1', 'diagnostico.ps1', 'enviar.ps1', 'gmail.py', 'icone.ico', 'instalador.ico', 'instalar.ps1', 'janela-instalar.ps1', 'medidas.ps1', 'modelos.json', 'navegador.cjs',
    'navegador\package-lock.json', 'navegador\package.json', 'otimizar.py', 'painel.ps1', 'perfil.py', 'pesquisa.py', 'requisitos-webui.txt', 'requisitos-windows.txt', 'selo.js', 'servicos.py', 'textos.json', 'textos.py', 'versoes.json', 'voz.cjs', 'voz.json', 'voz.py')
$app = Join-Path $produto 'app'
$achados = @(Get-ChildItem -LiteralPath $app -Recurse -File | ForEach-Object { $_.FullName.Substring($app.Length + 1) } | Where-Object { $_ -notlike '__pycache__\*' })
$diferenca = Compare-Object $lista $achados
if ($diferenca) { throw "A lista do pacote não bate com a pasta app: $(($diferenca | ForEach-Object { $_.InputObject + ' ' + $_.SideIndicator }) -join ', ')" }

$csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$comum = '/nologo', '/target:winexe', '/platform:x64', '/optimize+', '/codepage:65001', "/win32icon:$(Join-Path $app 'instalador.ico')", '/r:System.Windows.Forms.dll', '/r:System.Core.dll', '/r:System.Drawing.dll'
# O ícone ao lado do relógio vai dentro do pacote, como app\Pangloss.exe.
$bandeja = Join-Path $saida 'Pangloss.exe'
& (Join-Path $PSScriptRoot 'compilar-bandeja.ps1') -Saida $bandeja

Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::Open($zip, 'Create')
try { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $bandeja, 'Pangloss.exe'); foreach ($a in $lista) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, (Join-Path $app $a), $a.Replace('\', '/')) } } finally { $z.Dispose() }
& $csc $comum "/out:$exe" "/resource:$zip,app.zip" /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll (Join-Path $PSScriptRoot 'Instalador.cs')
if ($LASTEXITCODE) { throw 'A compilação falhou.' }
# O antivírus segura por instantes um .exe recém-criado: tenta por até 10 segundos.
foreach ($f in $zip, $bandeja) {
    for ($i = 1; Test-Path -LiteralPath $f; $i++) {
        try { Remove-Item -LiteralPath $f -Force -ErrorAction Stop } catch { if ($i -ge 40) { throw }; Start-Sleep -Milliseconds 250 }
    }
}
Get-Item -LiteralPath $exe | Select-Object FullName, Length, @{ n = 'SHA256'; e = { (Get-FileHash $_.FullName).Hash } } | Format-List
