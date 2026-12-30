# Abre a conversa, ligando o Pangloss se for preciso. Antes de a pessoa salvar as funções pela primeira vez, abre o painel.
. (Join-Path $PSScriptRoot 'comum.ps1')
$Raiz = Split-Path $PSScriptRoot
Set-Idioma '' $Raiz
if (-not (Read-Json (Join-Path $Raiz 'dados\config.json')).escolhido) { Start-Painel $Raiz; exit 0 }
$p = Start-Servicos $Raiz @('iniciar'); $p.WaitForExit()
if ($p.ExitCode) {
    Initialize-Janelas
    [void](Show-Caixa (Get-Frase $p) -Aviso)
    exit 1
}
Open-Conversa $Raiz
