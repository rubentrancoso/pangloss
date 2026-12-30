# Compila o ícone ao lado do relógio (Bandeja.cs) com o compilador que já vem no Windows. Usado pelo empacotador e pelo Instalar.cmd.
param([Parameter(Mandatory)][string]$Saida)
$ErrorActionPreference = 'Stop'
$csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$icone = Join-Path (Split-Path $PSScriptRoot) 'app\icone.ico'
& $csc /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/win32icon:$icone" /r:System.Windows.Forms.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Web.Extensions.dll "/out:$Saida" (Join-Path $PSScriptRoot 'Bandeja.cs')
if ($LASTEXITCODE) { throw 'A compilação do ícone falhou.' }
