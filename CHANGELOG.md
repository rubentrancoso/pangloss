# Changelog

[English](#english) · [Português](#português) · [Deutsch](#deutsch)

## English

### 0.3.21

- **Deep research is now marked as experimental.** In the **+** menu, an information icon next to it shows a note when you hover over it: it can take a long time, and it works better on computers with a stronger graphics card.
- **The model stays in memory for 1 hour after the last use, instead of 5 minutes.** After a short break, the answer starts without loading the model again. During that hour, the memory it uses stays occupied.

### 0.3.20

- **You can now see when Deep research is on.** A blue badge with its name appears in the message box while the switch is on; click it to open the menu and turn it off. The answer also shows a line saying it was made with Deep research.

### 0.3.19

- **Deep research, in the + menu of the conversation.** Turn it on and send a subject: the AI splits it into questions, searches in more than one language, reads several pages and delivers a report with its sources. It takes several minutes and works better in the Thinking mode. It appears when Internet search is turned on.

### 0.3.18

- **Better internet search.** Each search now brings six results instead of three, without the broken links that some engines returned. The screen also says which engines are used: several public ones, not only DuckDuckGo.

### 0.3.17

- **Experimental: choose the voice recognition by language.** A new tab, Voice (experimental), turns on TinyASR, the recognition made for Telegram, and downloads only the languages you tick. Speak one language per recording. It does not cover every language, so it comes turned off, and the normal recognition stays the default. Your voice does not leave the computer.

### 0.3.16

- **A clear message when the folder is on a disk that does not exist.** Before, choosing such a folder and clicking Install opened a technical error window. Now the installer asks for a folder on a disk of this computer.

### 0.3.15

- **See which models are already on your computer.** Each model in the list now has a sign: ✓ already downloaded, ☁ still to be downloaded. A new filter shows only the downloaded ones or only the ones still in the cloud. It works when installing, updating and changing models.

### 0.3.14

- **A second list, with abliterated models.** These are 16 versions modified by third parties not to refuse requests. The new Abliterated button, next to the memory filters, shows them when installing, updating or changing models. They have no safety filter and can answer worse, so Pangloss never suggests one on its own.

### 0.3.13

- **The date and time no longer ask for permission.** When the AI only needs to know what day or time it is, it now checks right away, as it already did with web searches. The terminal, files, programs and sending e-mail still ask.

### 0.3.12

- **More models, up to the largest that fit in a PC.** The list grew from 11 to 20, with new ones from Google, Meta (Muse), OpenAI, NVIDIA, Mistral, Alibaba, Xiaomi and Z.ai, including models for computers with 64, 96, 128 GB of memory or more. Each one says who makes it.
- **Filter by memory.** Above the list you can choose the computer's memory (RAM) and the graphics card's memory (VRAM). It starts with what suits your computer; choose "any" to see everything.
- **Better suggestion for large graphics cards.** A model that fits entirely in the card is now offered even when the computer itself has less memory.

### 0.3.11

- **Made for networks with many computers.** GitHub limits how many times each internet connection may ask for update details, and an office with more than five computers could reach that limit. Pangloss now reads only the public page of the latest version, and asks for the details when there is something to download. It still checks every 5 minutes.

### 0.3.10

- **See what changed.** The first item of the menu next to the clock, with the name and version, now opens the page with what is new in that version.

### 0.3.9

- **Faster answers with some models.** Some models guess the next words and check them afterwards. When most guesses are wrong, this makes the answer slower. Pangloss now tests with and without guessing on your computer and uses the faster way in every chat.
- **The measured speed is closer to a real chat.** The test used one repeated sentence, which is easy to guess and could show a speed far above the real one. Now it reads varied text and writes an explanation. Your number may go down without the computer being slower.
- **Optimizing no longer cuts an answer.** If the AI is answering, Pangloss asks you to wait instead of restarting the engine.
- **Slow disks no longer spoil the test.** The first reading of a large model can take more than two minutes. Pangloss now waits up to five, instead of dropping the most important test.
- **After updating, Pangloss measures this computer again**, once. It takes a few minutes.

### 0.3.8

- **Each computer appears once in the speed table.** Pangloss now sends a code made from the random number Windows creates when it is installed. The code is always the same on that computer, says nothing about who you are and cannot be turned back into that number. You see it in **Share** before sending.
- **No Cancel while sending.** After you click **Send**, Cancel and the window's X are off. They come back only if sending fails.

### 0.3.7

- **Share sends directly.** Check the data, click **Send** and it is done: the browser no longer opens. If the internet fails, the window stays open and you can try again.
- **The country is no longer guessed.** If you allowed sending technical data, version 0.3.6 used the country of the region chosen in Windows, which can be another country. Now the country only goes if you confirmed it in **Share** or if the Windows location, when already allowed, shows it.
- **Share does not guess either.** When the location is unknown, the country starts empty, or with the one you confirmed last time.

### 0.3.6

- **Help improve Pangloss, if you want to.** The installer and **Choose features** have a new box, unticked. With it, Pangloss sends the speed measurement to the public table and the diagnosis to the developer only, at most once a day or when the version, the model or the context changes. Chats, passwords, file names and your city are never sent.
- **Old measurements are completed.** If a saved measurement comes from an older version and lacks details, the performance window measures again on its own.

### 0.3.5

- **Share your speed without an account.** **Share**, in the performance window, now opens a Google form already filled in. You check it and click Submit; nothing is sent on its own. The answers go into a public table, updated once a day.
- **Only country and city are optional.** Pangloss fills them in when Windows can tell, and you can correct them or leave them out. Your exact position never leaves the computer.
- **More detail in the performance window.** It now also shows the memory type and modules, the model's bits and loading time, whether the computer is a laptop and plugged in, and the temperature and power limit of the graphics card during the test.

### 0.3.4

- **One chat window.** Opening the chat when it is already open now brings that window to the front instead of opening a second one.
- **The chat follows the update.** If the chat is open when you update, its window closes and opens again at the end, already on the new version. If the update fails or is cancelled, it opens again on the version you had.

### 0.3.3

- **New versions show up sooner.** Pangloss now checks every 5 minutes instead of 15, and also when the computer wakes up and when you open the menu of the icon next to the clock. The menu shows when it last checked and how many minutes are left until the next check.

### 0.3.2

- **Community.** There is now a place to ask questions, suggest ideas and show what you did: [the discussions page](https://github.com/rubentrancoso/pangloss/discussions). The end of the installation and the menu of the icon next to the clock open it. A small notice in a new chat says where to find it; close it once and it does not come back.
- **Share your speed.** The performance window has a new **Share** button. It copies the image and opens the page for speed results. Nothing is sent by itself: you decide there whether to publish.

### 0.3.1

- **On after updating.** If Pangloss was turned off when you updated, it stayed off afterwards. Now it always comes back on.
- **Check for updates.** A new item in the menu of the icon next to the clock, which always answers: there is a new version, you are up to date, or there was no connection. Pangloss also checks by itself when it starts and every time you open the chat, besides every 15 minutes.
- **Pangloss as an app.** The shortcut on the desktop and in the Start menu now opens Pangloss itself, and the chat window has its name and icon on the taskbar. While the chat is starting, a small window says so.
- **Old version out of memory.** Before replacing the files, the update checks that no program of the previous version is still running, closes any that is and writes it in the log.
- **Installer with its own icon.** `PanglossSetup.exe` is now orange with a gear, so it is not mistaken for the app.
- **Centered star.** In the icon next to the clock.
- **Better speed estimate.** For models that do not fit entirely on the graphics card, the estimate is closer to what was measured on real computers.

### 0.3.0

- **Switch models while updating.** Before it starts, the update shows the models that fit in this computer's memory, with the size, the speed and which one is the best choice. Yours is already selected: to keep it, just click **Update**. If you switch, the previous model stays on the computer. If the new one cannot be downloaded, the update finishes with the one you had.
- **Is each model worth it?** Under **Choose features**, the model list now shows how each one does on this computer: whether it is recommended, the speed, the download size and the memory it needs, next to the speed of the model you use today.
- **Recommendation by speed.** The recommendation used to go by size only. Now it also uses the speed measured on this computer. Speeds marked with "~" are estimates; the real one is measured after you switch.

### 0.2.1

- **Windows notification.** When a new version comes out, Windows shows a notification with **Update** and **Later**. It stays on the screen until you answer. The item in the menu of the icon next to the clock is still there.
- **Download on screen.** As soon as you confirm the update, a small window shows the progress of the download, says that the installer is about to open and goes away when it does.
- **Opening sign.** `PanglossSetup.exe` now shows "Opening Pangloss..." right away, instead of leaving you waiting with nothing on the screen.

### 0.2.0

- **Optimized for your computer.** At the end of the installation Pangloss recognizes the graphics card, its free memory and the processor, tries several ways of running the model and keeps the fastest one it measured. If there is room left on the card, conversations can also be longer. It takes a few minutes.
- **Updates optimize too.** If your copy was never optimized, this version does it during the update. If it already was and nothing changed, it is skipped. A different graphics card or model is measured again. Chats, features and files stay as they are.
- **Optimize again.** A new item in the menu of the icon next to the clock, for after you update the driver, plug in the laptop or close whatever was using the card.
- **Result on screen.** The installer and the features window show the measured speed and where the model runs. They also say what is holding the computer back: an outdated driver, battery power, heat, a card busy with other programs or a model too large for this computer. Pangloss never changes the driver or Windows by itself.
- **Narrower menu.** The line about the graphics card in the menu next to the clock is now short.
- **Clearer diagnostics.** The window now says when to run it: at any time, without interrupting an answer. It also carries the results of the optimization.
- **Waiting explained.** The first start takes longer because it sets up the chat database, and after a few idle minutes the model leaves the memory, so the next answer takes longer to start. The installer, the features window, the menu and the model description in the chat now say so.
- **Show performance.** A new item in the menu next to the clock opens a clean window with tokens per second, model, graphics card, processor and memory. You can measure on the spot and copy the image to share it. It does not include your name, the computer's name or your folders.

### 0.1.1

- **Modes in the model list.** If the model can think before it answers, you choose between **Fast** and **Thinking**. Models with adjustable thinking also get **Normal**. It is always the same model, with nothing extra to download.
- **Graphics card on screen.** The icon next to the clock and the features window show whether the graphics card is in use and how much of the model is on it.
- **Send diagnostics.** A new item in the menu of the icon next to the clock. It gathers details about the computer and the last start and opens an e-mail addressed to the developer. Nothing is sent by itself: you read it, delete whatever you like and click Send. It contains no chats or passwords.
- **Automatic updates.** The icon next to the clock checks GitHub every 15 minutes for a new version and tells you once. If you accept, Pangloss downloads it, checks the file and updates itself. Chats, settings and models are kept, and if something goes wrong the previous version comes back. Anyone on 0.1.0 needs to install 0.1.1 over it by hand, just this once.
- **Sharper icon next to the clock.** The drawing fills the whole space, and the status dot now has a dark border.
- **Clearer text for internet search.** The features window now explains that search has its own button in the chat and does not appear in the tools list.

### 0.1.0

- First version.

## Português

### 0.3.21

- **A Pesquisa aprofundada agora está marcada como experimental.** No menu **+**, um ícone de informação ao lado dela mostra um aviso ao passar o mouse: pode demorar muito e funciona melhor em máquinas com placa de vídeo mais forte.
- **O modelo fica 1 hora na memória depois do último uso, em vez de 5 minutos.** Depois de uma pausa curta, a resposta começa sem carregar o modelo de novo. Durante essa hora, a memória que ele usa continua ocupada.

### 0.3.20

- **Agora dá para ver quando a Pesquisa aprofundada está ligada.** Um selo azul com o nome dela aparece na caixa de texto enquanto a chave estiver ligada; clique nele para abrir o menu e desligar. A resposta também mostra uma linha avisando que foi feita com a Pesquisa aprofundada.

### 0.3.19

- **Pesquisa aprofundada, no menu + da conversa.** Ligue a chave e mande um assunto: a IA divide em perguntas, pesquisa em mais de um idioma, lê várias páginas e entrega um relatório com as fontes. Leva vários minutos e funciona melhor no modo Pensado. Aparece quando a Busca na internet está ligada.

### 0.3.18

- **Busca na internet melhor.** Cada busca agora traz seis resultados em vez de três, sem os links quebrados que alguns buscadores devolviam. A tela também diz quais buscadores são usados: vários públicos, não só o DuckDuckGo.

### 0.3.17

- **Experimental: escolher o reconhecimento de voz por língua.** Uma aba nova, Voz (experimental), liga o TinyASR, o reconhecimento feito para o Telegram, e baixa só as línguas que você marcar. Fale uma língua por gravação. Ele não atende todas as línguas; por isso vem desligado, e o reconhecimento normal continua sendo o padrão. Sua voz não sai do computador.

### 0.3.16

- **Mensagem clara quando a pasta fica em um disco que não existe.** Antes, escolher uma pasta assim e clicar em Instalar abria uma janela de erro técnica. Agora o instalador pede uma pasta em um disco deste computador.

### 0.3.15

- **Veja quais modelos já estão no seu computador.** Cada modelo da lista agora tem um sinal: ✓ já baixado, ☁ ainda por baixar. Um filtro novo mostra só os baixados ou só os que ainda estão na nuvem. Vale ao instalar, atualizar e trocar de modelo.

### 0.3.14

- **Uma segunda lista, com modelos abliterados.** São 16 versões modificadas por terceiros para não recusar pedidos. O novo botão Abliterados, ao lado dos filtros de memória, mostra essa lista ao instalar, atualizar ou trocar de modelo. Eles não têm filtro de segurança e podem responder pior, por isso o Pangloss nunca sugere um deles sozinho.

### 0.3.13

- **Data e hora sem pedir permissão.** Quando a IA só precisa saber o dia ou a hora, ela agora consulta direto, como já fazia com a busca na web. Terminal, arquivos, programas e envio de e-mail continuam pedindo.

### 0.3.12

- **Mais modelos, até os maiores que cabem num PC.** A lista passou de 11 para 20, com novos do Google, da Meta (Muse), da OpenAI, da NVIDIA, da Mistral, da Alibaba, da Xiaomi e da Z.ai, inclusive para computador com 64, 96, 128 GB de memória ou mais. Cada um diz quem o faz.
- **Filtro por memória.** Acima da lista você escolhe a memória do computador (RAM) e a da placa de vídeo (VRAM). Ela começa com o que serve para o seu computador; escolha "qualquer" para ver tudo.
- **Sugestão melhor para placas de vídeo grandes.** Um modelo que cabe inteiro na placa agora é oferecido mesmo quando o computador tem menos memória.

### 0.3.11

- **Pronto para redes com muitos computadores.** O GitHub limita quantas vezes cada conexão de internet pode pedir os dados de uma atualização, e um escritório com mais de cinco computadores podia chegar a esse limite. Agora o Pangloss lê só a página pública da última versão e pede os dados quando há o que baixar. Ele continua verificando a cada 5 minutos.

### 0.3.10

- **Veja o que mudou.** O primeiro item do menu ao lado do relógio, com o nome e a versão, agora abre a página com as novidades daquela versão.

### 0.3.9

- **Respostas mais rápidas em alguns modelos.** Alguns modelos adivinham as palavras seguintes e conferem depois. Quando erram muito, isso deixa a resposta mais lenta. O Pangloss agora testa com e sem adivinhação no seu computador e usa o jeito mais rápido em todas as conversas.
- **A velocidade medida ficou mais perto da conversa real.** O teste usava uma frase repetida, fácil de adivinhar, e podia mostrar uma velocidade bem acima da real. Agora ele lê um texto variado e escreve uma explicação. O seu número pode cair sem o computador ter ficado mais lento.
- **Otimizar não corta mais uma resposta.** Se a IA estiver respondendo, o Pangloss pede para esperar em vez de reiniciar o motor.
- **Disco lento não estraga mais o teste.** A primeira leitura de um modelo grande pode passar de dois minutos. Agora o Pangloss espera até cinco, em vez de descartar a prova mais importante.
- **Depois de atualizar, o Pangloss mede este computador outra vez**, uma única vez. Leva alguns minutos.

### 0.3.8

- **Cada computador aparece uma vez na tabela de velocidades.** O Pangloss agora envia um código feito a partir do número que o Windows sorteia ao ser instalado. O código é sempre o mesmo naquele computador, não diz quem você é e não permite voltar a esse número. Você o vê em **Compartilhar** antes de enviar.
- **Sem Cancelar durante o envio.** Depois de clicar em **Enviar**, o Cancelar e o X da janela ficam desligados. Só voltam se o envio falhar.

### 0.3.7

- **Compartilhar envia direto.** Confira os dados, clique em **Enviar** e pronto: o navegador não abre mais. Se a internet falhar, a janela continua aberta e você pode tentar de novo.
- **O país não é mais adivinhado.** Para quem permitiu o envio de dados técnicos, a versão 0.3.6 usava o país da região escolhida no Windows, que pode ser outro. Agora o país só vai se você o confirmou em **Compartilhar** ou se a localização do Windows, já permitida, o mostrar.
- **Compartilhar também não adivinha.** Sem a localização, o país começa vazio, ou com o que você confirmou da última vez.

### 0.3.6

- **Ajudar a melhorar o Pangloss, se você quiser.** O instalador e **Escolher funções** têm uma caixa nova, desmarcada. Com ela, o Pangloss envia a medição de velocidade para a tabela pública e o diagnóstico só para o desenvolvedor, no máximo uma vez por dia ou quando mudar a versão, o modelo ou o contexto. Nunca vão conversas, senhas, nomes de arquivos nem a sua cidade.
- **Medições antigas são completadas.** Se a medição guardada é de uma versão anterior e faltam dados, a janela de desempenho mede de novo sozinha.

### 0.3.5

- **Compartilhar a velocidade sem conta.** **Compartilhar**, na janela de desempenho, agora abre um formulário do Google já preenchido. Você confere e clica em Enviar; nada é enviado sozinho. As respostas vão para uma tabela pública, atualizada uma vez por dia.
- **Só país e cidade são opcionais.** O Pangloss os preenche quando o Windows sabe informar, e você pode corrigir ou não informar. A sua posição exata nunca sai do computador.
- **Mais detalhes na janela de desempenho.** Ela agora mostra também o tipo de memória e os pentes, os bits e o tempo de carregamento do modelo, se o computador é notebook e está na tomada, e a temperatura e o limite de energia da placa de vídeo durante o teste.

### 0.3.4

- **Uma janela de conversa só.** Abrir a conversa quando ela já está aberta agora traz essa janela para a frente, em vez de abrir uma segunda.
- **A conversa acompanha a atualização.** Se a conversa estiver aberta quando você atualizar, a janela fecha e abre de novo no final, já na versão nova. Se a atualização falhar ou for cancelada, ela abre de novo na versão que você tinha.

### 0.3.3

- **Versão nova aparece mais cedo.** O Pangloss agora verifica a cada 5 minutos, em vez de 15, e também quando o computador acorda e quando você abre o menu do ícone ao lado do relógio. O menu mostra quando foi a última verificação e quantos minutos faltam para a próxima.

### 0.3.2

- **Comunidade.** Agora existe um lugar para tirar dúvidas, dar ideias e mostrar o que você fez: [a página de conversas](https://github.com/rubentrancoso/pangloss/discussions). O fim da instalação e o menu do ícone ao lado do relógio abrem essa página. Um aviso pequeno na conversa nova diz onde ela está; feche uma vez e ele não volta.
- **Compartilhe sua velocidade.** A janela de desempenho tem um botão novo, **Compartilhar**. Ele copia a imagem e abre a página dos resultados de velocidade. Nada é enviado sozinho: você decide lá se publica.

### 0.3.1

- **Ligado depois de atualizar.** Se o Pangloss estivesse desligado na hora de atualizar, continuava desligado depois. Agora ele sempre volta ligado.
- **Verificar atualizações.** Um item novo no menu do ícone ao lado do relógio, que sempre responde: há versão nova, você está em dia ou não houve conexão. O Pangloss também verifica sozinho quando inicia e toda vez que você abre a conversa, além de a cada 15 minutos.
- **O Pangloss como aplicativo.** O atalho da área de trabalho e do menu Iniciar agora abre o próprio Pangloss, e a janela da conversa tem o nome e o ícone dele na barra de tarefas. Enquanto a conversa não abre, uma janelinha avisa.
- **Versão antiga fora da memória.** Antes de trocar os arquivos, a atualização confere se algum programa da versão anterior continua aberto, encerra o que houver e anota no registro.
- **Instalador com ícone próprio.** O `PanglossSetup.exe` agora é laranja, com uma engrenagem, para não ser confundido com o aplicativo.
- **Estrela centralizada.** No ícone ao lado do relógio.
- **Velocidade mais bem estimada.** Para modelos que não cabem inteiros na placa de vídeo, a estimativa chega mais perto do que foi medido em computadores reais.

### 0.3.0

- **Trocar de modelo ao atualizar.** Antes de começar, a atualização mostra os modelos que cabem na memória deste computador, com o tamanho, a velocidade e qual é o mais recomendado. O seu já vem marcado: para ficar com ele, é só clicar em **Atualizar**. Se você trocar, o modelo anterior continua guardado. Se o novo não puder ser baixado, a atualização termina com o que você já tinha.
- **Vale a pena trocar?** Em **Escolher funções**, a lista de modelos agora mostra como cada um se sai neste computador: se é recomendado, a velocidade, o tamanho do download e a memória que pede, ao lado da velocidade do modelo que você usa hoje.
- **Recomendação pela velocidade.** Antes, a recomendação era só pelo tamanho. Agora ela também usa a velocidade medida neste computador. As velocidades com "~" são estimativas; a real é medida depois da troca.

### 0.2.1

- **Aviso do Windows.** Quando sai uma versão nova, o Windows mostra um aviso com **Atualizar** e **Depois**. Ele fica na tela até você responder. O item no menu do ícone ao lado do relógio continua lá.
- **Download na tela.** Assim que você confirma a atualização, uma janelinha mostra o andamento do download, avisa que o instalador vai abrir e some quando ele aparece.
- **Sinal de abertura.** O `PanglossSetup.exe` agora mostra "Abrindo o Pangloss..." na hora, em vez de deixar você esperando sem nada na tela.

### 0.2.0

- **Otimizado para o seu computador.** No fim da instalação, o Pangloss reconhece a placa de vídeo, a memória livre dela e o processador, experimenta vários modos de rodar o modelo e guarda o mais rápido que mediu. Se sobrar espaço na placa, as conversas também podem ficar mais longas. Leva alguns minutos.
- **A atualização também otimiza.** Se a sua instalação nunca foi otimizada, esta versão faz isso durante a atualização. Se já foi e nada mudou, ela pula essa parte. Se a placa ou o modelo mudou, mede de novo. Conversas, funções e arquivos ficam como estão.
- **Otimizar de novo.** Item novo no menu do ícone ao lado do relógio, para usar depois de atualizar o driver, ligar o notebook na tomada ou fechar o que ocupava a placa.
- **Resultado na tela.** O instalador e a janela de funções mostram a velocidade medida e onde o modelo está rodando. Dizem também o que está segurando o computador: driver antigo, bateria, calor, placa ocupada por outros programas ou modelo grande demais. O Pangloss nunca mexe no driver nem no Windows por conta própria.
- **Menu mais estreito.** A linha da placa de vídeo no menu ao lado do relógio agora é curta.
- **Diagnóstico mais claro.** A janela agora diz quando usar: a qualquer momento, sem interromper uma resposta. Ele também leva os resultados da otimização.
- **Espera explicada.** A primeira subida demora mais porque prepara o banco das conversas e, depois de uns minutos parado, o modelo sai da memória e a resposta seguinte demora mais para começar. O instalador, a janela de funções, o menu e a descrição do modelo na conversa agora avisam.
- **Ver desempenho.** Um item novo no menu ao lado do relógio abre uma janela limpa com tokens por segundo, modelo, placa de vídeo, processador e memória. Dá para medir na hora e copiar a imagem para publicar. Ela não leva seu nome, o nome do computador nem suas pastas.

### 0.1.1

- **Modos na lista de modelos.** Se o modelo sabe pensar antes de responder, você escolhe entre **Rápido** e **Pensado**. Os modelos que permitem regular o quanto pensam ganham também o **Normal**. É sempre o mesmo modelo, sem baixar nada a mais.
- **Placa de vídeo na tela.** O ícone ao lado do relógio e a janela de funções mostram se a placa de vídeo está em uso e quanto do modelo está nela.
- **Enviar diagnóstico.** Item novo no menu do ícone ao lado do relógio. Ele reúne os dados do computador e da última subida e abre um e-mail endereçado ao desenvolvedor. Nada é enviado sozinho: você lê, apaga o que quiser e clica em Enviar. Não leva conversas nem senhas.
- **Atualização automática.** O ícone ao lado do relógio procura uma versão nova no GitHub a cada 15 minutos e avisa uma vez. Se você aceitar, o Pangloss baixa, confere o arquivo e se atualiza sozinho. Conversas, configurações e modelos são mantidos e, se algo der errado, a versão anterior volta. Quem tem a 0.1.0 precisa instalar a 0.1.1 por cima, à mão, só desta vez.
- **Ícone mais nítido ao lado do relógio.** O desenho ocupa todo o espaço, e a bolinha de estado agora tem borda escura.
- **Texto mais claro na busca na internet.** A janela de funções agora explica que a busca tem um botão próprio na conversa e não aparece na lista de ferramentas.

### 0.1.0

- Primeira versão.

## Deutsch

### 0.3.21

- **Die Gründliche Recherche ist jetzt als experimentell gekennzeichnet.** Im Menü **+** zeigt ein Infosymbol daneben einen Hinweis, wenn Sie mit der Maus darüberfahren: Sie kann lange dauern und läuft besser auf Computern mit einer stärkeren Grafikkarte.
- **Das Modell bleibt nach der letzten Nutzung 1 Stunde im Speicher statt 5 Minuten.** Nach einer kurzen Pause beginnt die Antwort, ohne das Modell neu zu laden. In dieser Stunde bleibt der genutzte Speicher belegt.

### 0.3.20

- **Jetzt ist zu sehen, wann die Gründliche Recherche eingeschaltet ist.** Solange der Schalter an ist, erscheint im Eingabefeld ein blaues Feld mit dem Namen; ein Klick darauf öffnet das Menü zum Ausschalten. Auch die Antwort zeigt eine Zeile, dass sie mit der Gründlichen Recherche erstellt wurde.

### 0.3.19

- **Gründliche Recherche im Menü + des Gesprächs.** Einschalten und ein Thema senden: Die KI teilt es in Fragen auf, sucht in mehr als einer Sprache, liest mehrere Seiten und liefert einen Bericht mit Quellen. Das dauert mehrere Minuten und klappt besser im Modus Gründlich. Erscheint, wenn die Internetsuche eingeschaltet ist.

### 0.3.18

- **Bessere Internetsuche.** Jede Suche liefert jetzt sechs statt drei Ergebnisse, ohne die defekten Links, die einige Suchmaschinen zurückgaben. Der Bildschirm nennt außerdem die verwendeten Suchmaschinen: mehrere öffentliche, nicht nur DuckDuckGo.

### 0.3.17

- **Experimentell: Spracherkennung nach Sprache wählen.** Ein neuer Tab, Sprache (experimentell), schaltet TinyASR ein, die für Telegram entwickelte Erkennung, und lädt nur die angekreuzten Sprachen herunter. Sprechen Sie pro Aufnahme eine Sprache. Sie deckt nicht alle Sprachen ab und ist deshalb ausgeschaltet; die normale Erkennung bleibt der Standard. Ihre Stimme verlässt den Computer nicht.

### 0.3.16

- **Klare Meldung, wenn der Ordner auf einem nicht vorhandenen Laufwerk liegt.** Bisher öffnete sich beim Klick auf Installieren ein technisches Fehlerfenster. Jetzt bittet das Installationsprogramm um einen Ordner auf einem Laufwerk dieses Computers.

### 0.3.15

- **Sehen, welche Modelle schon auf dem Computer sind.** Jedes Modell in der Liste hat jetzt ein Zeichen: ✓ schon heruntergeladen, ☁ noch herunterzuladen. Ein neuer Filter zeigt nur die heruntergeladenen oder nur die, die noch in der Cloud sind. Das gilt beim Installieren, beim Aktualisieren und beim Modellwechsel.

### 0.3.14

- **Eine zweite Liste mit abliterierten Modellen.** Das sind 16 Versionen, die Dritte so geändert haben, dass sie keine Anfragen ablehnen. Die neue Schaltfläche Abliteriert neben den Speicherfiltern zeigt sie beim Installieren, beim Aktualisieren und beim Modellwechsel. Sie haben keinen Schutzfilter und antworten eventuell schlechter, deshalb schlägt Pangloss nie von sich aus eines vor.

### 0.3.13

- **Datum und Uhrzeit ohne Nachfrage.** Wenn die KI nur wissen muss, welcher Tag oder wie spät es ist, sieht sie jetzt sofort nach, wie schon bei der Websuche. Terminal, Dateien, Programme und das Senden von E-Mails fragen weiterhin nach.

### 0.3.12

- **Mehr Modelle, bis zu den größten, die in einen PC passen.** Die Liste wuchs von 11 auf 20, mit neuen von Google, Meta (Muse), OpenAI, NVIDIA, Mistral, Alibaba, Xiaomi und Z.ai, auch für Computer mit 64, 96, 128 GB Arbeitsspeicher oder mehr. Bei jedem steht, von wem es ist.
- **Filter nach Speicher.** Über der Liste wählen Sie den Arbeitsspeicher (RAM) und den Speicher der Grafikkarte (VRAM). Zuerst erscheint, was zu Ihrem Computer passt; mit "beliebig" sehen Sie alles.
- **Besserer Vorschlag für große Grafikkarten.** Ein Modell, das ganz in die Grafikkarte passt, wird jetzt auch angeboten, wenn der Computer weniger Arbeitsspeicher hat.

### 0.3.11

- **Bereit für Netzwerke mit vielen Computern.** GitHub begrenzt, wie oft jeder Internetanschluss die Daten eines Updates abfragen darf, und ein Büro mit mehr als fünf Computern konnte diese Grenze erreichen. Pangloss liest jetzt nur die öffentliche Seite der neuesten Version und fragt die Daten erst ab, wenn es etwas herunterzuladen gibt. Gesucht wird weiterhin alle 5 Minuten.

### 0.3.10

- **Sehen, was neu ist.** Der erste Eintrag im Menü neben der Uhr, mit Name und Version, öffnet jetzt die Seite mit den Neuerungen dieser Version.

### 0.3.9

- **Schnellere Antworten bei einigen Modellen.** Einige Modelle raten die nächsten Wörter und prüfen sie danach. Liegen sie oft falsch, wird die Antwort langsamer. Pangloss testet jetzt auf Ihrem Computer mit und ohne Raten und nutzt in allen Chats den schnelleren Weg.
- **Die gemessene Geschwindigkeit liegt näher am echten Chat.** Der Test nutzte einen wiederholten Satz, der leicht zu erraten ist, und konnte weit mehr anzeigen, als im Chat erreicht wird. Jetzt liest er abwechslungsreichen Text und schreibt eine Erklärung. Ihr Wert kann sinken, ohne dass der Computer langsamer geworden ist.
- **Optimieren bricht keine Antwort mehr ab.** Wenn die KI gerade antwortet, bittet Pangloss Sie zu warten, statt die Engine neu zu starten.
- **Langsame Festplatten verfälschen den Test nicht mehr.** Das erste Laden eines großen Modells kann länger als zwei Minuten dauern. Pangloss wartet jetzt bis zu fünf Minuten, statt den wichtigsten Test zu verwerfen.
- **Nach dem Update misst Pangloss diesen Computer noch einmal**, ein einziges Mal. Das dauert einige Minuten.

### 0.3.8

- **Jeder Computer erscheint einmal in der Geschwindigkeitstabelle.** Pangloss sendet jetzt einen Code, der aus der Zufallszahl entsteht, die Windows bei der Installation anlegt. Der Code bleibt auf diesem Computer immer gleich, verrät nicht, wer Sie sind, und lässt sich nicht in diese Zahl zurückrechnen. Sie sehen ihn unter **Teilen**, bevor Sie senden.
- **Kein Abbrechen während des Sendens.** Nach dem Klick auf **Senden** sind Abbrechen und das X des Fensters ausgeschaltet. Sie kommen nur zurück, wenn das Senden fehlschlägt.

### 0.3.7

- **Teilen sendet direkt.** Angaben prüfen, auf **Senden** klicken, fertig: Der Browser öffnet sich nicht mehr. Klappt die Verbindung nicht, bleibt das Fenster offen und Sie können es noch einmal versuchen.
- **Das Land wird nicht mehr geraten.** Wenn Sie das Senden technischer Daten erlaubt hatten, nahm Version 0.3.6 das Land der in Windows gewählten Region, und das kann ein anderes sein. Jetzt wird das Land nur gesendet, wenn Sie es unter **Teilen** bestätigt haben oder der bereits erlaubte Windows-Standort es zeigt.
- **Auch Teilen rät nicht mehr.** Ist der Standort unbekannt, bleibt das Land zunächst leer oder zeigt das zuletzt bestätigte.

### 0.3.6

- **Pangloss verbessern helfen, wenn Sie möchten.** Das Installationsprogramm und **Funktionen wählen** haben ein neues Kästchen ohne Häkchen. Mit Häkchen sendet Pangloss die Geschwindigkeitsmessung an die öffentliche Tabelle und die Diagnose nur an den Entwickler, höchstens einmal am Tag oder wenn sich Version, Modell oder Kontext ändern. Gespräche, Passwörter, Dateinamen und Ihre Stadt werden nie gesendet.
- **Alte Messungen werden ergänzt.** Stammt eine gespeicherte Messung aus einer älteren Version und fehlen Angaben, misst das Leistungsfenster von selbst neu.

### 0.3.5

- **Geschwindigkeit ohne Konto teilen.** **Teilen** im Leistungsfenster öffnet jetzt ein schon ausgefülltes Google-Formular. Sie prüfen es und klicken auf Senden; von allein wird nichts gesendet. Die Antworten kommen in eine öffentliche Tabelle, die einmal am Tag aktualisiert wird.
- **Nur Land und Stadt sind freiwillig.** Pangloss trägt sie ein, wenn Windows sie kennt; Sie können sie ändern oder weglassen. Ihre genaue Position verlässt den Computer nie.
- **Mehr Details im Leistungsfenster.** Es zeigt jetzt auch Speichertyp und Module, die Bits und die Ladezeit des Modells, ob der Computer ein Notebook ist und am Netz hängt, sowie Temperatur und Leistungsgrenze der Grafikkarte während des Tests.

### 0.3.4

- **Nur ein Chatfenster.** Wenn der Chat schon offen ist, holt das Öffnen jetzt dieses Fenster nach vorn, statt ein zweites zu öffnen.
- **Der Chat geht mit der Aktualisierung mit.** Ist der Chat beim Aktualisieren offen, schließt sich das Fenster und öffnet sich am Ende wieder, schon mit der neuen Version. Schlägt die Aktualisierung fehl oder wird sie abgebrochen, öffnet er sich wieder mit der bisherigen Version.

### 0.3.3

- **Neue Versionen erscheinen früher.** Pangloss sucht jetzt alle 5 statt 15 Minuten, außerdem wenn der Computer aufwacht und wenn Sie das Menü des Symbols neben der Uhr öffnen. Das Menü zeigt, wann zuletzt gesucht wurde und in wie vielen Minuten die nächste Suche folgt.

### 0.3.2

- **Community.** Es gibt jetzt einen Ort, um Fragen zu stellen, Ideen vorzuschlagen und zu zeigen, was Sie gemacht haben: [die Diskussionsseite](https://github.com/rubentrancoso/pangloss/discussions). Das Ende der Installation und das Menü des Symbols neben der Uhr öffnen sie. Ein kleiner Hinweis in einem neuen Chat sagt, wo Sie sie finden; einmal geschlossen, erscheint er nicht wieder.
- **Geschwindigkeit teilen.** Das Leistungsfenster hat eine neue Schaltfläche, **Teilen**. Sie kopiert das Bild und öffnet die Seite für Geschwindigkeitsergebnisse. Nichts wird von selbst gesendet: Sie entscheiden dort, ob Sie es veröffentlichen.

### 0.3.1

- **Nach dem Aktualisieren eingeschaltet.** War Pangloss beim Aktualisieren ausgeschaltet, blieb es danach aus. Jetzt ist es danach immer eingeschaltet.
- **Nach Updates suchen.** Ein neuer Eintrag im Menü des Symbols neben der Uhr, der immer antwortet: Es gibt eine neue Version, Sie sind auf dem neuesten Stand oder es gab keine Verbindung. Pangloss sucht außerdem von selbst beim Start und jedes Mal, wenn Sie den Chat öffnen, zusätzlich zu alle 15 Minuten.
- **Pangloss als App.** Die Verknüpfung auf dem Desktop und im Startmenü öffnet jetzt Pangloss selbst, und das Chatfenster trägt in der Taskleiste seinen Namen und sein Symbol. Bis der Chat offen ist, zeigt ein kleines Fenster das an.
- **Alte Version nicht mehr im Speicher.** Bevor die Dateien ersetzt werden, prüft die Aktualisierung, ob noch ein Programm der vorherigen Version läuft, beendet es und vermerkt das im Protokoll.
- **Installationsprogramm mit eigenem Symbol.** `PanglossSetup.exe` ist jetzt orange mit einem Zahnrad, damit Sie es nicht mit der App verwechseln.
- **Zentrierter Stern.** Im Symbol neben der Uhr.
- **Genauere Geschwindigkeitsschätzung.** Bei Modellen, die nicht ganz auf die Grafikkarte passen, liegt die Schätzung näher an dem, was auf echten Computern gemessen wurde.

### 0.3.0

- **Modell beim Aktualisieren wechseln.** Vor dem Start zeigt die Aktualisierung die Modelle, die in den Arbeitsspeicher dieses Computers passen, mit Größe, Geschwindigkeit und der besten Wahl. Ihres ist schon markiert: Um es zu behalten, klicken Sie einfach auf **Aktualisieren**. Wenn Sie wechseln, bleibt das bisherige Modell gespeichert. Lässt sich das neue nicht herunterladen, endet die Aktualisierung mit dem bisherigen.
- **Lohnt sich der Wechsel?** Unter **Funktionen wählen** zeigt die Modellliste jetzt, wie sich jedes Modell auf diesem Computer schlägt: ob es empfohlen ist, die Geschwindigkeit, die Downloadgröße und den nötigen Arbeitsspeicher, neben der Geschwindigkeit Ihres jetzigen Modells.
- **Empfehlung nach Geschwindigkeit.** Bisher richtete sich die Empfehlung nur nach der Größe. Jetzt zählt auch die auf diesem Computer gemessene Geschwindigkeit. Werte mit "~" sind Schätzungen; der echte Wert wird nach dem Wechsel gemessen.

### 0.2.1

- **Windows-Benachrichtigung.** Erscheint eine neue Version, zeigt Windows eine Benachrichtigung mit **Aktualisieren** und **Später**. Sie bleibt auf dem Bildschirm, bis Sie antworten. Der Eintrag im Menü des Symbols neben der Uhr ist weiterhin da.
- **Download auf dem Bildschirm.** Sobald Sie das Update bestätigen, zeigt ein kleines Fenster den Fortschritt des Downloads, kündigt das Installationsprogramm an und verschwindet, wenn es erscheint.
- **Hinweis beim Öffnen.** `PanglossSetup.exe` zeigt jetzt sofort „Pangloss wird geöffnet...“, statt Sie ohne Anzeige warten zu lassen.

### 0.2.0

- **Für Ihren Computer optimiert.** Am Ende der Installation erkennt Pangloss die Grafikkarte, ihren freien Speicher und den Prozessor, probiert mehrere Arten aus, das Modell auszuführen, und behält die schnellste gemessene. Bleibt Platz auf der Karte, können auch die Gespräche länger werden. Das dauert einige Minuten.
- **Auch Updates optimieren.** Wurde Ihre Installation noch nie optimiert, holt diese Version das beim Update nach. Ist es schon geschehen und hat sich nichts geändert, wird der Schritt übersprungen. Bei einer anderen Grafikkarte oder einem anderen Modell wird neu gemessen. Gespräche, Funktionen und Dateien bleiben, wie sie sind.
- **Erneut optimieren.** Ein neuer Punkt im Menü des Symbols neben der Uhr, zum Beispiel nach einem Treiber-Update, nach dem Anschließen des Netzteils oder nach dem Schließen von Programmen, die die Karte belegt haben.
- **Ergebnis auf dem Bildschirm.** Das Installationsprogramm und das Funktionsfenster zeigen die gemessene Geschwindigkeit und wo das Modell läuft. Sie nennen auch, was den Computer bremst: ein alter Treiber, Akkubetrieb, Hitze, eine von anderen Programmen belegte Karte oder ein zu großes Modell. Pangloss ändert weder den Treiber noch Windows von sich aus.
- **Schmaleres Menü.** Die Zeile zur Grafikkarte im Menü neben der Uhr ist jetzt kurz.
- **Klarere Diagnose.** Das Fenster sagt jetzt, wann sie sinnvoll ist: jederzeit, ohne eine Antwort zu unterbrechen. Sie enthält auch die Ergebnisse der Optimierung.
- **Wartezeiten erklärt.** Der erste Start dauert länger, weil die Chat-Datenbank angelegt wird. Nach einigen Minuten Pause verlässt das Modell den Speicher, und die nächste Antwort beginnt später. Das Installationsprogramm, das Fenster mit den Funktionen, das Menü und die Modellbeschreibung im Chat weisen jetzt darauf hin.
- **Leistung anzeigen.** Ein neuer Eintrag im Menü neben der Uhr öffnet ein übersichtliches Fenster mit Tokens pro Sekunde, Modell, Grafikkarte, Prozessor und Arbeitsspeicher. Sie können sofort messen und das Bild zum Teilen kopieren. Es enthält weder Ihren Namen noch den Namen des Computers oder Ihre Ordner.

### 0.1.1

- **Modi in der Modellliste.** Kann das Modell vor der Antwort nachdenken, wählen Sie zwischen **Schnell** und **Gründlich**. Modelle mit einstellbarem Denkaufwand bekommen zusätzlich **Normal**. Es ist immer dasselbe Modell, ohne weiteren Download.
- **Grafikkarte auf dem Bildschirm.** Das Symbol neben der Uhr und das Fenster mit den Funktionen zeigen, ob die Grafikkarte benutzt wird und wie viel vom Modell darauf liegt.
- **Diagnose senden.** Neuer Eintrag im Menü des Symbols neben der Uhr. Er sammelt Angaben zum Computer und zum letzten Start und öffnet eine E-Mail an den Entwickler. Nichts wird von selbst gesendet: Sie lesen den Text, löschen, was Sie möchten, und klicken auf Senden. Gespräche und Passwörter sind nicht enthalten.
- **Automatische Updates.** Das Symbol neben der Uhr sucht alle 15 Minuten auf GitHub nach einer neuen Version und meldet sie einmal. Wenn Sie zustimmen, lädt Pangloss sie herunter, prüft die Datei und aktualisiert sich selbst. Gespräche, Einstellungen und Modelle bleiben erhalten, und wenn etwas schiefgeht, kommt die vorherige Version zurück. Wer 0.1.0 hat, muss 0.1.1 dieses eine Mal selbst darüber installieren.
- **Schärferes Symbol neben der Uhr.** Die Zeichnung füllt den ganzen Platz, und der Statuspunkt hat jetzt einen dunklen Rand.
- **Klarerer Text zur Internetsuche.** Das Fenster mit den Funktionen erklärt jetzt, dass die Suche eine eigene Schaltfläche im Chat hat und nicht in der Werkzeugliste steht.

### 0.1.0

- Erste Version.
