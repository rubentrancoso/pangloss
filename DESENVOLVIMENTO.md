# Notas de manutenção

## Ícone ao lado do relógio

Cada instalação tem o seu, e ele não interfere em outra instalação no mesmo computador. A bolinha mostra o estado: verde (ligada), amarela (trabalhando ou religando), vermelha (algo não voltou) e cinza (desligada).

A cada 10 segundos ele confere se tudo está no ar. Se algo tiver caído, religa só o que caiu e avisa. Se a pessoa desligou, não religa. Ele inicia com o Windows e liga a IA de novo se ela estava ligada; dá para desmarcar isso no menu do ícone. Funciona sem administrador, por isso não é um serviço do Windows: só trabalha com o usuário dentro da conta dele.

## Roteiro de teste em outro computador

Copie `saida\PanglossSetup.exe` e a pasta `testes`.

1. **Antes de tudo**, rode `testes\ConferirLimpeza.cmd`. Ele guarda uma foto do computador.
2. Instale com o modelo sugerido. Anote o tempo e qualquer aviso do Windows.
3. Crie o usuário e faça uma pergunta.
4. Ligue **Busca** e pergunte algo de hoje.
5. Ligue **Navegador** e peça para abrir um site.
6. Ligue **Arquivos** e peça para criar um texto numa pasta de teste.
7. Ligue **Terminal** e peça a versão do Windows.
8. Se quiser, ligue **Gmail** e **Drive** e peça para listar algo. Não precisa enviar e-mail.
9. Reinicie o computador. O ícone precisa voltar sozinho ao lado do relógio e ficar verde.
10. Desinstale, marcando a opção de apagar também as configurações, e rode `ConferirLimpeza.cmd` de novo. Tem que aparecer "Não sobrou nada com cara de Pangloss".

Se algo falhar, antes de desinstalar guarde a pasta `registro`, que fica dentro da pasta da instalação. Olhe o conteúdo antes de mandar para alguém.

## Para quem mantém

| Pasta | Conteúdo |
|---|---|
| `app\` | O que vai para o computador da pessoa |
| `empacotador\` | Gera o `.exe`; `Bandeja.cs` é o ícone ao lado do relógio. O `.exe` já o leva pronto; pelo `Instalar.cmd` ele é compilado durante a instalação |
| `testes\` | Conferidor da limpeza |
| `saida\` | O `.exe` pronto (fora do Git) |

Gerar o instalador leva segundos e usa o compilador que já vem no Windows:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File empacotador\gerar-instalador.ps1
```

O `.exe` só abre os scripts de `app\`. Mudou algo lá, gere de novo. Arquivo novo em `app\` precisa entrar na lista do `gerar-instalador.ps1`: ela é fechada para nenhum dado pessoal ir junto por engano.

- **Mudar um texto ou acrescentar uma língua:** `app\textos.json` (e `para`, em `app\modelos.json`). Cada frase tem `pt`, `en` e `de`; `{0}` e `{1}` recebem valores e precisam existir em todas. Nenhuma frase para o usuário fica dentro dos scripts.
- **Mudar o link "Entrar em contato com o desenvolvedor":** `$Contato`, no começo de `app\comum.ps1`.
- **Mudar o ícone:** `empacotador\gerar-icone.ps1` desenha `app\icone.ico`.
- **Trocar ou acrescentar modelo:** `app\modelos.json`, com o nome usado no Ollama, tamanho, memória e `bits` da quantização (16 ou mais aparece como não quantizado). `leve`: usa só parte do modelo por vez e anda bem sem caber na placa de vídeo. `basico`: pequeno demais para ser recomendado. `so_texto`: não lê imagens.
- **Atualizar uv, Node, Ollama ou o modelo de documentos:** `app\versoes.json`, com versão, endereço, tamanho e SHA-256. Em `gravados_mb` fica o tamanho esperado das duas instalações do Python; só serve para a barra de progresso.
- **Atualizar Open WebUI ou Windows-MCP:** `app\requisitos-*.txt`, sempre com os hashes.
- **Instalar sem janela:** `PanglossSetup.exe -Pasta C:\Pangloss -Modelo qwen3.5:4b` (com `-Lingua pt`, `en` ou `de`, se quiser escolher)
- **Desinstalar sem janela nem pergunta:** `PanglossSetup.exe -Desinstalar -Pasta C:\Pangloss` (guarda as configurações; com `-Tudo`, apaga tudo)
- Os `.ps1` rodam no PowerShell 5.1 e precisam ser salvos em UTF-8 com BOM.

Tudo fica em `%LOCALAPPDATA%\Pangloss`, em portas só locais a partir de 28080 (Ollama em 28434), para não atrapalhar um Ollama ou Open WebUI que a pessoa já tenha.
