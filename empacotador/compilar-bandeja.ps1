# Compila o ícone ao lado do relógio (Bandeja.cs) com o compilador que já vem no Windows. Usado pelo empacotador e pelo Instalar.cmd.
param([Parameter(Mandatory)][string]$Saida)
$ErrorActionPreference = 'Stop'
$csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
# As notificações do Windows: as descrições delas também já vêm no Windows.
$net = Split-Path $csc
$avisos = @('Windows.UI.winmd', 'Windows.Data.winmd', 'Windows.Foundation.winmd' | ForEach-Object { '/r:' + (Join-Path $env:SystemRoot "System32\WinMetadata\$_") }) + "/r:$net\System.Runtime.dll" + "/r:$net\System.Runtime.InteropServices.WindowsRuntime.dll"
$icone = Join-Path (Split-Path $PSScriptRoot) 'app\icone.ico'
& $csc /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/win32icon:$icone" /r:System.Windows.Forms.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Web.Extensions.dll /r:System.Management.dll $avisos "/out:$Saida" (Join-Path $PSScriptRoot 'Bandeja.cs')
if ($LASTEXITCODE) { throw 'A compilação do ícone falhou.' }
