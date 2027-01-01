# Pangloss

**English** · [Português](README.pt.md) · [Deutsch](README.de.md)

An artificial intelligence that runs on your own Windows computer. One installer, no subscription, no administrator rights.

Pangloss puts together free, ready-made programs ([Open WebUI](https://github.com/open-webui/open-webui), [Ollama](https://github.com/ollama/ollama), [Playwright MCP](https://github.com/microsoft/playwright-mcp) and [Windows-MCP](https://github.com/CursorTouch/Windows-MCP)) and sets them up for you. You choose a model, choose what the AI may use, and start chatting.

> **An early release.** So far Pangloss has been tested on only two computers. If something fails on yours, [open an issue](https://github.com/rubentrancoso/pangloss/issues).

**Questions, ideas or something to show?** [Join the community](https://github.com/rubentrancoso/pangloss/discussions). You can write in English, Portuguese or German.

## Install

You need 64-bit Windows 10 (1809) or 11, an Intel or AMD processor, at least 8 GB of memory, and about 14 GB of free disk space plus the size of the model.

1. Download `PanglossSetup.exe` from the [releases page](https://github.com/rubentrancoso/pangloss/releases).
2. Open it. Windows will probably show a warning; see below.
3. Choose the model. The installer already suggests one for your computer.
4. Wait. It downloads several GB. If the internet drops, click **Try again** and it continues from where it stopped.
5. Click **Choose features**, tick what the AI may use and save. The chat opens and asks you to create a user, which exists only on your computer.

### "Windows protected your PC"

Windows shows this blue screen because the installer has no digital signature, which is a paid certificate. It means that Windows does not know the publisher; it does not mean that a virus was found.

To continue, click **More info** and then **Run anyway**. Do this only if you downloaded the file from the releases page of this repository.

To check that the file is the original, run this in PowerShell and compare the result with the SHA256 shown on the releases page:

```powershell
Get-FileHash .\PanglossSetup.exe
```

## Models

| Model | Download | Memory | Quantized | Good for |
|---|---:|---:|---|---|
| Qwen 3.5 0.8B | 1.3 GB | 8 GB | 8 bits | By Alibaba (China). The smallest. To try out or chat; weak at using the features. |
| Qwen 3.5 2B | 2.7 GB | 8 GB | 8 bits | By Alibaba (China). Simple computers. Chat and short texts. |
| Qwen 3.5 4B | 3.4 GB | 12 GB | 4 bits | By Alibaba (China). Ordinary computers without a strong graphics card. |
| Gemma 4 E2B | 4.3 GB | 12 GB | 4 bits | By Google. Light, for ordinary computers. |
| Gemma 4 E4B | 6.1 GB | 16 GB | 4 bits | By Google. More capable than E2B; better with an 8 GB graphics card. |
| Qwen 3.5 9B | 6.6 GB | 16 GB | 4 bits | By Alibaba (China). A good balance with an 8 GB graphics card. |
| MiMo V2.6 9B | 6.6 GB | 16 GB | 4 bits | By Xiaomi (China). Made for coding and step-by-step tasks; better with an 8 GB graphics card. |
| Gemma 4 12B | 7.2 GB | 16 GB | 4 bits | By Google. A good balance; faster with a 12 GB graphics card. |
| GPT-OSS 20B | 13.8 GB | 24 GB | 4 bits | By OpenAI. Strong; faster with a 16 GB graphics card. |
| Gemma 4 26B | 15.6 GB | 32 GB | 4 bits | By Google. Strong; depends less on the graphics card. |
| Qwen 3.8 27B | 17.8 GB | 32 GB | 4 bits | By Alibaba (China). Strong. Needs a 24 GB graphics card to be fast. |
| Gemma 4 31B | 18.9 GB | 32 GB | 4 bits | By Google. Strong. Needs a 24 GB graphics card to be fast. |
| GLM 4.7 Flash | 19.0 GB | 32 GB | 4 bits | By Z.ai (China). Strong at coding; depends less on the graphics card. Text only: it does not read images. |
| Muse Glimmer 1.5 30B | 19.2 GB | 32 GB | 4 bits | By Meta. Strong. Needs a 24 GB graphics card to be fast. |
| Qwen 4 35B | 37.0 GB | 48 GB | 4 bits | By Alibaba (China). Very capable; depends less on the graphics card. |
| Mistral 5 Nano 95B | 53.0 GB | 64 GB | 4 bits | By Mistral (France), preview version. Very capable. Text only. The license has conditions for very large companies. |
| GPT-OSS 120B | 65.4 GB | 96 GB | 4 bits | By OpenAI. Very capable; depends less on the graphics card. Text only: it does not read images. |
| Qwen 3.5 122B | 81.4 GB | 128 GB | 4 bits | By Alibaba (China). Very capable. For computers with 128 GB of memory or a 96 GB graphics card. |
| Nemotron 3.5 Super | 90.2 GB | 128 GB | 4 bits | By NVIDIA. Very capable; made for long tasks. Better with a large graphics card. |
| Qwen 3.8 Flash Next | 120.1 GB | 160 GB | 4 bits | By Alibaba (China), preview version. The largest on the list. The license has conditions for very large companies. |

The memory column is a recommendation, not a measurement. The installer shows how each model should behave on your computer. A quantized model is compressed to use less memory, with a small loss of quality.

The list starts with the models that suit your computer. The first two filters above it, one for the computer's memory (RAM) and one for the graphics card's memory (VRAM), show the ones for another size, or all of them. The largest ones are meant for computers with 96 GB of memory or more. The sign next to each model tells you whether it is already on your computer (✓) or still has to be downloaded (☁), and the third filter shows only one group or the other.

### Abliterated models

An *abliterated* model is an existing model that someone else modified so that it does not refuse requests. The **Abliterated** button, next to the filters, swaps the list for these versions; press it again to go back.

| Model | Download | Memory | Quantized | Modified by |
|---|---:|---:|---|---|
| Qwen 3.5 0.8B abliterated | 1.0 GB | 8 GB | 8 bits | huihui_ai |
| Qwen 3.5 2B abliterated | 2.7 GB | 8 GB | 8 bits | huihui_ai |
| Qwen 3.5 4B abliterated | 3.3 GB | 12 GB | 4 bits | huihui_ai |
| Gemma 4 E2B abliterated | 4.4 GB | 12 GB | 4 bits | huihui_ai |
| Gemma 4 E4B abliterated | 6.3 GB | 16 GB | 4 bits | huihui_ai |
| Qwen 3.5 9B abliterated | 6.6 GB | 16 GB | 4 bits | huihui_ai |
| Gemma 4 12B abliterated | 7.6 GB | 16 GB | 4 bits | huihui_ai |
| GPT-OSS 20B abliterated | 13.8 GB | 24 GB | 4 bits | huihui_ai |
| Qwen 3.8 27B abliterated | 17.7 GB | 32 GB | 4 bits | huihui_ai |
| Gemma 4 26B abliterated | 18.0 GB | 32 GB | 4 bits | huihui_ai |
| GLM 4.7 Flash abliterated | 18.8 GB | 32 GB | 4 bits | huihui_ai |
| Gemma 4 31B abliterated | 19.9 GB | 32 GB | 4 bits | huihui_ai |
| Muse Glimmer 1.5 30B abliterated | 21.1 GB | 32 GB | 4 bits | robit |
| Qwen 4 35B abliterated | 36.1 GB | 48 GB | 4 bits | huihui_ai |
| Qwen 3.5 122B abliterated | 81.4 GB | 128 GB | 4 bits | huihui_ai |
| GPT-OSS 120B abliterated | 87.9 GB | 128 GB | 4 bits | huihui_ai |

They have no safety filter, so they can answer with wrong, offensive or dangerous content, and the change can make the answers worse. They are not made or endorsed by the companies behind the original models, and what is done with them is up to you. Pangloss never suggests one: it only downloads one if you choose it. The AI keeps asking for permission to use the terminal, files and programs, as with any other model.

### Fast or thinking

If the model can think before it answers, it appears with more than one mode in the chat's model list. None of them downloads anything extra:

- **Fast** answers right away, with little or no thinking.
- **Thinking** reasons before it answers. It is slower and helps with hard tasks.
- **Normal** appears only for models that let you set how much they think.

## Features

Everything comes turned off. You turn on only what you want and can change it later from the icon next to the clock.

| Feature | What it does | What you need to do | Asks for permission in the chat? |
|---|---|---|---|
| Internet search | Searches several public engines (Yahoo, Yandex, DuckDuckGo and others) and reads the pages | Nothing | No |
| Browser | Opens and clicks on websites in a separate window, without your accounts | Nothing (uses your Chrome or Edge) | No |
| Files | Reads, creates, changes and deletes files in any folder you can access | Nothing | Yes |
| Google Drive | Works in your Google Drive folder | Have [Google Drive for desktop](https://www.google.com/drive/download/) | Yes |
| Gmail | Reads e-mails, writes drafts and sends them when you say so | Paste a Google app password | Only to send |
| Terminal and Windows control | Runs commands and operates programs | Accept the warning | Yes |

Permission is asked the first time in each chat and lasts until the end of that chat.

**Before turning features on:**

- **Files** and **Terminal** reach everything you can reach on the computer, and can delete things. AI makes mistakes: keep a backup of what matters.
- The model runs on your computer, and your chats stay there. **Search**, **Browser**, **Gmail** and **Google Drive** use the internet, so what you search, open, send or save there leaves your computer.
- Google Docs, Sheets and Slides files are only shortcuts in the Drive folder, and the AI cannot read them. PDF, Word, Excel and text files work.

### Voice (experimental)

You can already speak instead of typing: the microphone in the chat uses Whisper, which covers many languages. The **Voice (experimental)** tab of the control window offers another option, [TinyASR](https://github.com/dkaraush/tinyasr), the recognition made for Telegram. You tick the languages you speak and only those are downloaded.

It is experimental because it does not recognize every language (48 to choose from) and has had little testing in Pangloss. Speak one language per recording: you can tick several and switch from one recording to the next, but if you switch midway, part of it is lost or comes out wrong. It comes turned off. Turn it off again and the normal recognition is back. Either way, your voice does not leave the computer.

## Updating

The icon next to the clock asks GitHub whether a new version is out: when it starts, when you open the chat or its menu, when the computer wakes up and every 5 minutes. The menu shows when it last asked and how many minutes are left until the next time. To ask right away, use **Check for updates** in its menu. None of your data goes with the question. When there is one, it tells you: accept, and Pangloss downloads it, checks the file and updates itself. Before it starts, you can switch models, seeing how fast each one should be on your computer. Chats and settings stay as they are, and no model is deleted. If the chat is open, its window closes and opens again at the end. If something goes wrong halfway, the previous version comes back.

Version 0.1.0 does not do this yet. To move on from it, download the new installer and install to the same folder.

## Uninstall

Open `uninstall.exe` in the installation folder, or use Windows Settings > Apps. It removes the programs, models and shortcuts, and checks for leftovers. Your settings and chats are kept in case you come back, unless you choose to delete them too.

## Language

The installer, the panel and the messages are in English, Portuguese and German. The language starts the same as Windows and can be changed at the top of the installer.

## Build it yourself

The installer is built in seconds with the compiler that comes with Windows:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File empacotador\gerar-instalador.ps1
```

The result is `saida\PanglossSetup.exe`. The code comments and the [maintenance notes](DESENVOLVIMENTO.md) are in Portuguese.

## The name

*Pangloss* comes from Greek and means "all tongues". He is also the tutor in Voltaire's *Candide* who has an explanation for everything, even when he is wrong. It is a good reminder for anyone using an AI.

## If something goes wrong

Right-click the icon next to the clock and choose **Send diagnostics**. Pangloss gathers details about the computer, the graphics card and the last start, and opens an e-mail already addressed to the developer. Nothing is sent by itself: you read the text, delete whatever you like and only then click Send. It contains no chats or passwords.

**Help improve Pangloss.** The installer and the **Choose features** window have a box for this, and it starts unticked. If you tick it, Pangloss sends the speed measurement to the public table, with your country only when it is certain and never your city, and with a code that only serves to list each computer once, and the diagnosis to the developer only, at most once a day or when the version, the model or the context changes. Chats, passwords and file names are never sent. To stop, untick the box.

The same menu and the features window show whether the graphics card is in use.

**Slow answers?** Pangloss measures the model at the end of the installation and keeps the fastest way of running it on your computer. After you update the graphics driver, plug in the laptop or close whatever was using the card, choose **Optimize again** in the same menu. It takes a few minutes, and the chat is unavailable meanwhile.

**How fast is it?** Choose **Show performance** in the same menu to see tokens per second and the parts of your computer, measure again and copy the image. **Share** shows these numbers and, when you click Send, puts them straight into the public speed table; you need no account. Country and city are optional: Pangloss fills them in from the Windows location when it can, and your exact position never leaves the computer. The [speed results](SPEED-RESULTS.md) table is updated once a day.

## Contact

Made by Ruben Trancoso. To talk about installing AI in your company, [find me on LinkedIn](https://www.linkedin.com/in/rubentrancoso/).

## License

[MIT](LICENSE). The programs and models that the installer downloads have their own licenses: see [THIRD-PARTY.md](THIRD-PARTY.md).
