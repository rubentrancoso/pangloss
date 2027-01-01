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
9. Na aba **Voz (experimental)**, ligue, marque duas línguas, salve e fale pelo microfone da conversa. Desligue e confira que a voz normal continua funcionando.
10. Reinicie o computador. O ícone precisa voltar sozinho ao lado do relógio e ficar verde.
11. Desinstale, marcando a opção de apagar também as configurações, e rode `ConferirLimpeza.cmd` de novo. Tem que aparecer "Não sobrou nada com cara de Pangloss".

Se algo falhar, use **Enviar diagnóstico** no menu do ícone. Antes de desinstalar, guarde também a pasta `registro`, que fica dentro da pasta da instalação. Olhe o conteúdo antes de mandar para alguém.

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
- **Mudar o endereço da comunidade:** `comunidade`, em `app\versoes.json`. Dele saem o convite no fim da instalação e o item do menu do ícone. O aviso na conversa nova (`convite`, em `app\servicos.py`) só aponta para o menu do ícone: um link ali trocaria a conversa pela página. O `id` desse aviso não pode mudar: é por ele que o navegador lembra que a pessoa já o fechou.
- **Mudar o que é compartilhado:** `Get-Linhas`, em `app\medidas.ps1`, monta os números; `$Formulario` e `$Perguntas`, em `app\compartilhar.ps1`, dizem para qual formulário e qual pergunta cada um vai. Só país e cidade são opcionais; o que não deu para medir vai como `not available`. O `codigo` é um hash do número que o Windows sorteia ao ser instalado (`Get-Codigo`) e só serve para o computador não se repetir na tabela. No formulário, a pergunta dele não pode ser obrigatória: até a 0.3.7 ele não é enviado. Pergunta nova cria coluna na planilha, então `CAMPOS`, em `.github/speed-results.mjs`, muda junto. A janela **Compartilhar** só envia depois do clique em **Enviar**.
- **Mudar o envio automático:** só acontece com a caixa **Ajudar a melhorar o Pangloss** marcada (`ajudar`, em `dados\config.json`). `app\enviar.ps1` manda a medição ao formulário público e a medição com o diagnóstico, num texto JSON só, a um formulário cujas respostas ficam numa planilha privada (`$Relatorio` e `$PerguntaRelatorio`). Vai no máximo uma vez por dia, ou quando mudam a versão, o modelo ou o contexto; o resultado fica em `registro\envio.log`. Para ver o texto sem enviar nada: `powershell -ExecutionPolicy Bypass -File app\enviar.ps1 -Mostrar`. Se mudar o que é enviado, mude também `ajudar.explica`, em `app\textos.json`.
- **Mudar a tabela de velocidades:** `.github\speed-results.mjs` lê a planilha das respostas, recusa o que não tem a forma do que o Pangloss manda e escreve `SPEED-RESULTS.md`. `.github\workflows\speed-results.yml` faz isso uma vez por dia. As colunas da planilha são lidas pela ordem: pergunta nova no formulário precisa entrar em `CAMPOS`. Peça de fabricante desconhecido precisa entrar em `peca`. O GitHub desliga a tarefa depois de 60 dias sem mudança no repositório; para religar, abra **Actions** no site.
- **Atualizar a lista de cidades:** `empacotador\gerar-cidades.py`, com o arquivo do GeoNames.
- **Mudar o e-mail que recebe o diagnóstico:** `$EmailContato`, no mesmo arquivo. O texto é montado por `servicos.py diagnostico` e mostrado por `app\diagnostico.ps1`, que nunca envia nada sozinho.
- **Mudar os modos (Rápido, Normal, Pensado):** a função `modos`, em `app\perfil.py`. Ela usa o que o Ollama informa sobre o raciocínio de cada modelo; `servicos.py` cadastra um item por modo, todos com o mesmo modelo. Os nomes ficam em `modo.*`, no `textos.json`.
- **Mudar a otimização:** `app\otimizar.py`. `rodar` mede o modelo com cada candidato (divisão entre placa e processador, núcleos, memória da conversa sem compressão, Vulkan, placa integrada) e só troca o modo automático por outro pelo menos 10% mais rápido. O resultado fica em `dados\config.json`, em `otimizado`, um por modelo, com a placa e as versões de quando foi medido; `ollama.exe` recebe os ajustes por variáveis de ambiente. Se a placa, o modelo ou a versão do Ollama mudar, mede de novo na atualização seguinte. Para obrigar todos a medir de novo, aumente `REGRA`. Uma falha na medição nunca derruba a instalação.
- **Mudar a velocidade estimada e a recomendação:** `Get-Ritmo`, `Get-Velocidade`, `Get-ModeloSugerido` e `Get-Situacao`, em `app\comum.ps1`. A estimativa parte do que já foi medido neste computador; sem medição boa, a recomendação é só pelo tamanho. `$Fluente` é o mínimo de tokens/s para recomendar. `Test-Cabe` diz se um modelo roda na memória ou na placa, e `Select-Modelos` aplica os filtros de memória, de placa e de baixado ou na nuvem e o botão dos abliterados das janelas. `Test-Baixado` diz se o modelo já está na pasta, e `Get-Sinal` dá o sinal (✓ ou ☁) que aparece na lista.
- **Mudar o ícone:** `empacotador\gerar-icone.ps1` desenha `app\icone.ico` (o programa) e `app\instalador.ico` (o `PanglossSetup.exe`, com a engrenagem). O do relógio, com a bolinha do estado, é desenhado em `Bandeja.cs` (`Desenhar`).
- **Trocar ou acrescentar modelo:** `app\modelos.json`, com o nome usado no Ollama, tamanho, memória e `bits` da quantização (16 ou mais aparece como não quantizado). `por_vez`: quantos GB ele lê por palavra, quando usa só parte do modelo por vez; daí saem a velocidade estimada e se anda bem fora da placa de vídeo. Sem isto, vale o tamanho inteiro. `basico`: pequeno demais para ser recomendado. `so_texto`: não lê imagens. `original`: marca um abliterado (modificado por terceiros para não recusar pedidos) e diz qual é o modelo de origem na lista; ele só aparece com o botão ligado e nunca é recomendado.
- **Atualizar o TinyASR:** `app\voz.json`, com endereço de versão fixa, tamanho e SHA-256 de cada arquivo. `voz.py` recebe o som do Open WebUI (sempre em 127.0.0.1) e `voz.cjs` roda o reconhecimento no Node.
- **Atualizar uv, Node, Ollama ou o modelo de documentos:** `app\versoes.json`, com versão, endereço, tamanho e SHA-256. Em `gravados_mb` fica o tamanho esperado das duas instalações do Python; só serve para a barra de progresso.
- **Atualizar Open WebUI ou Windows-MCP:** `app\requisitos-*.txt`, sempre com os hashes.
- **Publicar uma versão nova:** mude `produto` em `app\versoes.json`, escreva o que mudou no `CHANGELOG.md`, gere o instalador e crie no GitHub um release com a etiqueta `v` + versão (`v0.2.0`) e o arquivo `PanglossSetup.exe`, com esse nome exato. Rascunho e pré-release são ignorados. As instalações descobrem sozinhas em até 5 minutos (`Procurar`, em `Bandeja.cs`), e o arquivo baixado é conferido com o SHA-256 que o GitHub informa. A troca é feita por `instalar.ps1 -Atualizar`: a versão antiga fica em `antes\` até a nova responder, e `-Desfazer` a devolve.
- **Instalar sem janela:** `PanglossSetup.exe -Pasta C:\Pangloss -Modelo qwen3.5:4b` (com `-Lingua pt`, `en` ou `de`, se quiser escolher)
- **Desinstalar sem janela nem pergunta:** `PanglossSetup.exe -Desinstalar -Pasta C:\Pangloss` (guarda as configurações; com `-Tudo`, apaga tudo)
- Os `.ps1` rodam no PowerShell 5.1 e precisam ser salvos em UTF-8 com BOM.

Tudo fica em `%LOCALAPPDATA%\Pangloss`, em portas só locais a partir de 28080 (Ollama em 28434), para não atrapalhar um Ollama ou Open WebUI que a pessoa já tenha.
