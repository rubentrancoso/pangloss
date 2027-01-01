# Pangloss

[English](README.md) · **Português** · [Deutsch](README.de.md)

Uma inteligência artificial que roda no seu próprio computador com Windows. Um instalador só, sem assinatura e sem precisar de administrador.

O Pangloss junta programas gratuitos e prontos ([Open WebUI](https://github.com/open-webui/open-webui), [Ollama](https://github.com/ollama/ollama), [Playwright MCP](https://github.com/microsoft/playwright-mcp) e [Windows-MCP](https://github.com/CursorTouch/Windows-MCP)) e deixa tudo configurado. Você escolhe o modelo, escolhe o que a IA pode usar e começa a conversar.

> **Ainda no começo.** Até agora o Pangloss só foi testado em dois computadores. Se algo falhar no seu, [avise aqui](https://github.com/rubentrancoso/pangloss/issues).

**Dúvidas, ideias ou algo para mostrar?** [Participe da comunidade](https://github.com/rubentrancoso/pangloss/discussions). Pode escrever em português, inglês ou alemão.

## Instalar

Você precisa de Windows 10 (1809) ou 11 de 64 bits, processador Intel ou AMD, pelo menos 8 GB de memória e cerca de 14 GB livres no disco, mais o tamanho do modelo.

1. Baixe o `PanglossSetup.exe` na [página de versões](https://github.com/rubentrancoso/pangloss/releases).
2. Abra o arquivo. O Windows provavelmente vai mostrar um aviso; veja abaixo.
3. Escolha o modelo. O instalador já sugere um para o seu computador.
4. Espere. São vários GB. Se a internet cair, clique em **Tentar de novo** e ele continua de onde parou.
5. Clique em **Escolher funções**, marque o que a IA pode usar e salve. A conversa abre e pede para criar um usuário, que existe só no seu computador.

### "O Windows protegeu o computador"

O Windows mostra essa tela azul porque o instalador não tem assinatura digital, que é um certificado pago. Ela quer dizer que o Windows não conhece quem fez o programa; não quer dizer que encontrou um vírus.

Para continuar, clique em **Mais informações** e depois em **Executar assim mesmo**. Só faça isso se você baixou o arquivo na página de versões deste repositório.

Para conferir se o arquivo é o original, rode isto no PowerShell e compare o resultado com o SHA256 que aparece na página de versões:

```powershell
Get-FileHash .\PanglossSetup.exe
```

## Modelos

| Modelo | Baixa | Memória | Quantizado | Para quê |
|---|---:|---:|---|---|
| Qwen 3.5 0.8B | 1,3 GB | 8 GB | 8 bits | Da Alibaba (China). O menor. Para experimentar ou conversar; fraco para usar as funções. |
| Qwen 3.5 2B | 2,7 GB | 8 GB | 8 bits | Da Alibaba (China). Computador simples. Conversa e textos curtos. |
| Qwen 3.5 4B | 3,4 GB | 12 GB | 4 bits | Da Alibaba (China). Computador comum, sem placa de vídeo forte. |
| Gemma 4 E2B | 4,3 GB | 12 GB | 4 bits | Do Google. Leve, para computador comum. |
| Gemma 4 E4B | 6,1 GB | 16 GB | 4 bits | Do Google. Mais capaz que o E2B; melhor com placa de vídeo de 8 GB. |
| Qwen 3.5 9B | 6,6 GB | 16 GB | 4 bits | Da Alibaba (China). Bom equilíbrio com placa de vídeo de 8 GB. |
| MiMo V2.6 9B | 6,6 GB | 16 GB | 4 bits | Da Xiaomi (China). Voltado a programação e tarefas em etapas; melhor com placa de vídeo de 8 GB. |
| Gemma 4 12B | 7,2 GB | 16 GB | 4 bits | Do Google. Bom equilíbrio; mais rápido com placa de vídeo de 12 GB. |
| GPT-OSS 20B | 13,8 GB | 24 GB | 4 bits | Da OpenAI. Forte; mais rápido com placa de vídeo de 16 GB. |
| Gemma 4 26B | 15,6 GB | 32 GB | 4 bits | Do Google. Forte; não depende tanto da placa de vídeo. |
| Qwen 3.8 27B | 17,8 GB | 32 GB | 4 bits | Da Alibaba (China). Forte. Pede placa de vídeo de 24 GB para ser rápido. |
| Gemma 4 31B | 18,9 GB | 32 GB | 4 bits | Do Google. Forte. Pede placa de vídeo de 24 GB para ser rápido. |
| GLM 4.7 Flash | 19,0 GB | 32 GB | 4 bits | Da Z.ai (China). Forte em programação; não depende tanto da placa de vídeo. Só texto: não lê imagens. |
| Muse Glimmer 1.5 30B | 19,2 GB | 32 GB | 4 bits | Da Meta. Forte. Pede placa de vídeo de 24 GB para ser rápido. |
| Qwen 4 35B | 37,0 GB | 48 GB | 4 bits | Da Alibaba (China). Muito capaz; não depende tanto da placa de vídeo. |
| Mistral 5 Nano 95B | 53,0 GB | 64 GB | 4 bits | Da Mistral (França), versão prévia. Muito capaz. Só texto. A licença tem condições para empresas muito grandes. |
| GPT-OSS 120B | 65,4 GB | 96 GB | 4 bits | Da OpenAI. Muito capaz; não depende tanto da placa de vídeo. Só texto: não lê imagens. |
| Qwen 3.5 122B | 81,4 GB | 128 GB | 4 bits | Da Alibaba (China). Muito capaz. Para computador com 128 GB de memória ou placa de vídeo de 96 GB. |
| Nemotron 3.5 Super | 90,2 GB | 128 GB | 4 bits | Da NVIDIA. Muito capaz; feito para tarefas longas. Melhor com placa de vídeo grande. |
| Qwen 3.8 Flash Next | 120,1 GB | 160 GB | 4 bits | Da Alibaba (China), versão prévia. O maior da lista. A licença tem condições para empresas muito grandes. |

A coluna de memória é uma recomendação, não uma medição. O instalador mostra como cada modelo deve ficar no seu computador. Um modelo quantizado é comprimido para usar menos memória, com uma pequena perda de qualidade.

A lista começa com os modelos que servem para o seu computador. Os dois primeiros filtros acima dela, um pela memória do computador (RAM) e outro pela memória da placa de vídeo (VRAM), mostram os de outro tamanho, ou todos. Os maiores são para computador com 96 GB de memória ou mais. O sinal ao lado de cada modelo diz se ele já está no seu computador (✓) ou se ainda precisa ser baixado (☁), e o terceiro filtro mostra só um grupo ou só o outro.

### Modelos abliterados

Um modelo *abliterado* é um modelo já existente que outra pessoa modificou para que ele não recuse pedidos. O botão **Abliterados**, ao lado dos filtros, troca a lista por essas versões; aperte de novo para voltar.

| Modelo | Baixa | Memória | Quantizado | Modificado por |
|---|---:|---:|---|---|
| Qwen 3.5 0.8B abliterated | 1,0 GB | 8 GB | 8 bits | huihui_ai |
| Qwen 3.5 2B abliterated | 2,7 GB | 8 GB | 8 bits | huihui_ai |
| Qwen 3.5 4B abliterated | 3,3 GB | 12 GB | 4 bits | huihui_ai |
| Gemma 4 E2B abliterated | 4,4 GB | 12 GB | 4 bits | huihui_ai |
| Gemma 4 E4B abliterated | 6,3 GB | 16 GB | 4 bits | huihui_ai |
| Qwen 3.5 9B abliterated | 6,6 GB | 16 GB | 4 bits | huihui_ai |
| Gemma 4 12B abliterated | 7,6 GB | 16 GB | 4 bits | huihui_ai |
| GPT-OSS 20B abliterated | 13,8 GB | 24 GB | 4 bits | huihui_ai |
| Qwen 3.8 27B abliterated | 17,7 GB | 32 GB | 4 bits | huihui_ai |
| Gemma 4 26B abliterated | 18,0 GB | 32 GB | 4 bits | huihui_ai |
| GLM 4.7 Flash abliterated | 18,8 GB | 32 GB | 4 bits | huihui_ai |
| Gemma 4 31B abliterated | 19,9 GB | 32 GB | 4 bits | huihui_ai |
| Muse Glimmer 1.5 30B abliterated | 21,1 GB | 32 GB | 4 bits | robit |
| Qwen 4 35B abliterated | 36,1 GB | 48 GB | 4 bits | huihui_ai |
| Qwen 3.5 122B abliterated | 81,4 GB | 128 GB | 4 bits | huihui_ai |
| GPT-OSS 120B abliterated | 87,9 GB | 128 GB | 4 bits | huihui_ai |

Eles não têm filtro de segurança: podem responder com conteúdo errado, ofensivo ou perigoso, e a modificação pode piorar as respostas. Não são feitos nem aprovados pelas empresas dos modelos originais, e o uso é por sua conta. O Pangloss nunca sugere um deles: só baixa se você escolher. A IA continua pedindo permissão para usar o terminal, os arquivos e os programas, como com qualquer outro modelo.

### Rápido ou pensado

Se o modelo sabe pensar antes de responder, ele aparece com mais de um modo na lista de modelos da conversa. Nenhum deles baixa nada a mais:

- **Rápido** responde logo, pensando pouco ou nada.
- **Pensado** raciocina antes de responder. Demora mais e ajuda em tarefas difíceis.
- **Normal** só aparece nos modelos que permitem regular o quanto pensam.

## Funções

Todas vêm desligadas. Você liga só o que quiser e pode mudar depois, no ícone ao lado do relógio.

| Função | O que faz | O que falta fazer | Pede autorização na conversa? |
|---|---|---|---|
| Busca na internet | Pesquisa em vários buscadores públicos (Yahoo, Yandex, DuckDuckGo e outros) e lê as páginas | Nada | Não |
| Navegador | Abre e clica em sites numa janela separada, sem as suas contas | Nada (usa o seu Chrome ou Edge) | Não |
| Arquivos | Lê, cria, muda e apaga arquivos em qualquer pasta que você acessa | Nada | Sim |
| Google Drive | Trabalha na sua pasta do Google Drive | Ter o [Google Drive para computador](https://www.google.com/drive/download/) | Sim |
| Gmail | Lê e-mails, cria rascunhos e envia quando você manda | Colar uma senha de app do Google | Só para enviar |
| Terminal e controle do Windows | Roda comandos e mexe em programas | Aceitar o aviso | Sim |

A autorização é pedida na primeira vez de cada conversa e vale até o fim dela.

**Antes de ligar as funções:**

- **Arquivos** e **Terminal** alcançam tudo o que você alcança no computador, e podem apagar coisas. A IA erra: tenha cópia do que é importante.
- O modelo roda no seu computador, e as conversas ficam nele. **Busca**, **Navegador**, **Gmail** e **Google Drive** usam a internet; o que você pesquisar, abrir, enviar ou gravar por eles sai do computador.
- Documentos, planilhas e apresentações criados no próprio Google são só atalhos na pasta do Drive, e a IA não consegue ler. PDF, Word, Excel e texto funcionam.

### Voz (experimental)

Falar em vez de digitar já funciona: o microfone da conversa usa o Whisper, que atende muitas línguas. A aba **Voz (experimental)** da janela de controle oferece outra opção, o [TinyASR](https://github.com/dkaraush/tinyasr), o reconhecimento feito para o Telegram. Você marca as línguas que fala e só elas são baixadas.

É experimental porque não reconhece todas as línguas (são 48 para escolher) e ainda foi pouco testado no Pangloss. Fale uma língua por gravação: dá para marcar várias e trocar de uma gravação para outra, mas, se você trocar no meio, uma parte some ou sai errada. Vem desligado. Desligou, volta o reconhecimento normal. Nos dois casos, sua voz não sai do computador.

## Atualizar

O ícone ao lado do relógio pergunta ao GitHub se saiu uma versão nova: quando inicia, quando você abre a conversa ou o menu dele, quando o computador acorda e a cada 5 minutos. O menu mostra quando foi a última vez e quantos minutos faltam para a próxima. Para perguntar na hora, use **Verificar atualizações** no menu dele. Nenhum dado seu vai junto. Quando houver, ele avisa: aceite, e o Pangloss baixa, confere o arquivo e se atualiza. Antes de começar, você pode trocar de modelo, vendo a velocidade esperada de cada um no seu computador. Conversas e configurações ficam como estão, e nenhum modelo é apagado. Se a conversa estiver aberta, a janela dela fecha e abre de novo no final. Se algo der errado no meio, a versão anterior volta.

A versão 0.1.0 ainda não faz isso. Para sair dela, baixe o instalador novo e instale na mesma pasta.

## Desinstalar

Abra o `uninstall.exe` na pasta da instalação, ou use Configurações > Aplicativos do Windows. Ele tira os programas, os modelos e os atalhos, e confere se sobrou algo. Suas configurações e conversas ficam guardadas caso você volte, a não ser que você escolha apagar também.

## Língua

O instalador, o painel e as mensagens existem em português, inglês e alemão. A língua começa igual à do Windows e pode ser trocada no alto do instalador.

## Gerar o instalador você mesmo

Leva segundos e usa o compilador que já vem no Windows:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File empacotador\gerar-instalador.ps1
```

O resultado fica em `saida\PanglossSetup.exe`. Veja também as [notas de manutenção](DESENVOLVIMENTO.md).

## O nome

*Pangloss* vem do grego e quer dizer "todas as línguas". É também o professor do *Cândido*, de Voltaire, que tem explicação para tudo, mesmo quando está errado. Um bom lembrete para quem usa uma IA.

## Se algo não for bem

No ícone ao lado do relógio, clique com o botão direito em **Enviar diagnóstico**. O Pangloss reúne os dados do computador, da placa de vídeo e da última subida e abre um e-mail já endereçado ao desenvolvedor. Nada é enviado sozinho: você lê o texto, apaga o que quiser e só então clica em Enviar. Ele não leva conversas nem senhas.

**Ajudar a melhorar o Pangloss.** O instalador e a janela **Escolher funções** têm uma caixa para isso, que vem desmarcada. Se você a marcar, o Pangloss envia a medição de velocidade para a tabela pública, com o país só quando ele é certo e nunca com a cidade, e com um código que só serve para cada computador aparecer uma vez, e o diagnóstico só para o desenvolvedor, no máximo uma vez por dia ou quando mudam a versão, o modelo ou o contexto. Nunca vão conversas, senhas nem nomes de arquivos. Para parar, desmarque a caixa.

O mesmo menu e a janela de funções mostram se a placa de vídeo está em uso.

**Respostas lentas?** O Pangloss mede o modelo no fim da instalação e guarda o jeito mais rápido de rodá-lo no seu computador. Depois de atualizar o driver da placa, ligar o notebook na tomada ou fechar o que ocupava a placa, escolha **Otimizar de novo** no mesmo menu. Leva alguns minutos, e a conversa fica fora do ar enquanto isso.

**Qual é a velocidade?** Escolha **Ver desempenho** no mesmo menu para ver os tokens por segundo e as peças do seu computador, medir de novo e copiar a imagem. **Compartilhar** mostra esses números e, ao clicar em Enviar, manda-os direto para a tabela pública de velocidades; não precisa de conta. País e cidade são opcionais: o Pangloss os preenche pela localização do Windows quando consegue, e a sua posição exata nunca sai do computador. A tabela de [resultados de velocidade](SPEED-RESULTS.md) é atualizada uma vez por dia.

## Contato

Feito por Ruben Trancoso. Para falar sobre instalar IA na sua empresa, [me encontre no LinkedIn](https://www.linkedin.com/in/rubentrancoso/).

## Licença

[MIT](LICENSE). Os programas e modelos que o instalador baixa têm as próprias licenças: veja [THIRD-PARTY.md](THIRD-PARTY.md).
