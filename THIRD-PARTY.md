# Third-party software

The MIT license in this repository covers only the Pangloss code: the installer, the panel, the tray icon and the scripts that connect the parts.

Pangloss does not include the programs below. The installer downloads them from their official sources onto the user's computer, and each one keeps its own license.

| Component | What it does in Pangloss | License |
|---|---|---|
| [Open WebUI](https://github.com/open-webui/open-webui) 0.14.3 | Chat page and internet search | [Open WebUI License](https://docs.openwebui.com/license/) |
| [Ollama](https://github.com/ollama/ollama) 0.40.26 | Runs the models | MIT |
| [Playwright MCP](https://github.com/microsoft/playwright-mcp) 0.0.88 | Browser | Apache 2.0 |
| [Windows-MCP](https://github.com/CursorTouch/Windows-MCP) 0.9.1 | Files, Google Drive folder, terminal and Windows control | MIT |
| [uv](https://github.com/astral-sh/uv) 0.14.0 | Installs Python and its packages | Apache 2.0 or MIT |
| [Python](https://www.python.org/), in the [python-build-standalone](https://github.com/astral-sh/python-build-standalone) builds | Runs Open WebUI and Windows-MCP | [PSF License](https://docs.python.org/3/license.html), plus the licenses of the libraries it includes |
| [Node.js](https://github.com/nodejs/node) 26.15.1 | Runs Playwright MCP and TinyASR | [MIT, plus the licenses of the libraries it includes](https://github.com/nodejs/node/blob/main/LICENSE) |
| [all-MiniLM-L6-v2](https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2) | Search inside documents | Apache 2.0 |
| [TinyASR](https://github.com/dkaraush/tinyasr) | Speech recognition, optional and experimental. Downloaded only when turned on | [Apache 2.0](https://github.com/dkaraush/tinyasr/blob/main/LICENSE) |

The Python packages they need are listed, with exact versions, in `app/requisitos-webui.txt` and `app/requisitos-windows.txt`. The Node.js packages are in `app/navegador/package-lock.json`.

## City names

`app/cidades.txt` is included in Pangloss. It is a reduced version of the `cities15000` list from [GeoNames](https://www.geonames.org), published under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). `empacotador/gerar-cidades.py` shows what was changed.

## Models

The user chooses the model, and it is downloaded from the [Ollama library](https://ollama.com/library). Qwen 3.5, Qwen 3.8 27B, Qwen 4, Gemma 4, GPT-OSS and Muse Glimmer 1.5 are published under Apache 2.0; GLM 4.7 Flash and MiMo V2.6 under MIT; Nemotron 3.5 Super under OpenMDW 1.1. Two are preview versions with conditions for very large companies and for selling the model as a service: Mistral 5 Nano (Mistral 5 Ecosystem Open-Weight license) and Qwen 3.8 Flash Next (Qwen Community License). The license of each model is on its page in the library.

## Open WebUI branding

Pangloss does not change the Open WebUI name or logo. If you install it for other people, read its license first: removing or replacing that branding is not allowed above 50 users in 30 days without permission or an enterprise license.

All names and trademarks belong to their owners. Pangloss is not affiliated with any of these projects.
