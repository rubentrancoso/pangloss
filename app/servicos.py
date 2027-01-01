"""Liga, desliga e mostra o estado do Pangloss. Só biblioteca padrão do Python.

Uso: servicos.py iniciar | parar | estado | placa | diagnostico | configurar <arquivo.json>
     servicos.py vigiar   (religa o que caiu; quem chama é o ícone perto do relógio)
     servicos.py baixar-modelo <arquivo de progresso> [modelo]
     servicos.py baixar-voz <arquivo de progresso> <idiomas>   (reconhecimento de voz experimental)
     servicos.py otimizar [modelo] [--se-precisar]   (mede e guarda o modo mais rápido neste computador)
Tudo escuta apenas em 127.0.0.1 e grava apenas dentro da pasta da instalação.
Só encerra processos que ele mesmo iniciou, confirmados por número e hora de criação.
"""
import contextlib, ctypes, errno, gzip, hashlib, http.client, json, msvcrt, os, re, secrets, shutil, socket, sqlite3, subprocess, sys, time, traceback, urllib.error, urllib.request
from ctypes import wintypes
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP, PROG, DADOS, CASA = RAIZ / 'app', RAIZ / 'programas', RAIZ / 'dados', RAIZ / 'casa'
CONFIG, ESTADO, REGISTRO = DADOS / 'config.json', DADOS / 'processos.json', RAIZ / 'registro'
# Existe enquanto o usuário quer a IA ligada: diz ao ícone perto do relógio o que conferir e religar.
MEDIDA = DADOS / 'medida.json'   # a última medição pedida depois da otimização
LIGADO = DADOS / 'ligado.json'
sys.path.insert(0, str(APP))
import otimizar  # noqa: E402
import pesquisa  # noqa: E402
import perfil  # noqa: E402
from textos import LINGUAS, TEXTOS, idioma, t  # noqa: E402

FUNCOES = ('busca', 'navegador', 'arquivos', 'terminal', 'gmail', 'drive')
PORTAS = {'ollama': 28434, 'webui': 28081, 'navegador': 28082, 'windows': 28083, 'voz': 28084, 'autorizador': 28085, 'gmail': 28086}
ORDEM = ('ollama', 'autorizador', 'gmail', 'navegador', 'windows', 'voz', 'webui')
SEM_JANELA = 0x08000000
DONO = 'pangloss'   # marca dos cadastros de modelo feitos por este programa

k32 = ctypes.WinDLL('kernel32', use_last_error=True)
k32.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]; k32.OpenProcess.restype = wintypes.HANDLE
k32.GetExitCodeProcess.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
k32.GetProcessTimes.argtypes = [wintypes.HANDLE] + [ctypes.POINTER(wintypes.FILETIME)] * 4
k32.CloseHandle.argtypes = [wintypes.HANDLE]


class Falha(Exception):
    """Erro com mensagem pronta para o usuário."""


class Ocupado(Falha):
    """Outra tarefa está em andamento."""


def ler(caminho, padrao=None):
    try:
        return json.loads(caminho.read_text(encoding='utf-8-sig'))
    except FileNotFoundError:
        return padrao


def gravar(caminho, valor):
    caminho.parent.mkdir(parents=True, exist_ok=True)
    tmp = caminho.with_suffix('.tmp')
    tmp.write_text(json.dumps(valor, ensure_ascii=False, indent=1), encoding='utf-8')
    # Se outra parte do programa estiver lendo o arquivo neste instante, o Windows recusa a troca: espera e repete.
    for vez in range(20):
        try:
            return os.replace(tmp, caminho)
        except PermissionError:
            if vez == 19:
                raise
            time.sleep(.05)


def nascimento(pid):
    """Hora de criação do processo, ou None se ele já não existe."""
    h = k32.OpenProcess(0x1000, False, pid)
    if not h:
        return None
    try:
        codigo = wintypes.DWORD()
        if not k32.GetExitCodeProcess(h, ctypes.byref(codigo)) or codigo.value != 259:
            return None
        t = [wintypes.FILETIME() for _ in range(4)]
        if not k32.GetProcessTimes(h, *(ctypes.byref(x) for x in t)):
            return None
        return (t[0].dwHighDateTime << 32) | t[0].dwLowDateTime
    finally:
        k32.CloseHandle(h)


def porta_livre(porta):
    with socket.socket() as s:
        s.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        try:
            s.bind(('127.0.0.1', porta))
            return True
        except OSError:
            return False


def pedir(url, dados=None, espera=3):
    sem_proxy = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    corpo = None if dados is None else json.dumps(dados).encode()
    return sem_proxy.open(urllib.request.Request(url, corpo, {'Content-Type': 'application/json'}), timeout=espera)


def endereco(nome, porta):
    return f'http://127.0.0.1:{porta}' + {'ollama': '/api/version', 'webui': '/health', 'autorizador': '/health', 'voz': '/health'}.get(nome, '/mcp')


def responde(nome, porta):
    url = endereco(nome, porta)
    try:
        with pedir(url) as r:
            return r.status == 200
    except urllib.error.HTTPError as e:
        # Servidor MCP não tem rota de saúde: recusar um GET sem sessão prova que está de pé.
        return url.endswith('/mcp') and e.code in (400, 405, 406)
    except (OSError, ValueError):
        return False


def config():
    c = ler(CONFIG, {})
    c.setdefault('modelo', '')
    c.setdefault('contexto', 16384)
    c['funcoes'] = {f: bool(c.get('funcoes', {}).get(f, False)) for f in FUNCOES}
    c.setdefault('pasta_trabalho', str(Path.home() / 'Documents'))
    c.setdefault('pasta_drive', '')
    c.setdefault('ajudar', False)   # enviar a medição e o diagnóstico: só com a permissão da pessoa
    c.setdefault('voz', {'ligada': False, 'linguas': []})   # reconhecimento de voz experimental
    if 'portas' not in c:
        # Se alguma porta já estiver em uso neste computador, desloca o conjunto todo.
        for salto in range(0, 1000, 100):
            tentativa = {n: p + salto for n, p in PORTAS.items()}
            if all(porta_livre(p) for p in tentativa.values()):
                c['portas'] = tentativa
                break
        else:
            raise Falha(t('servico.portas'))
        gravar(CONFIG, c)
    if 'voz' not in c['portas']:   # instalação anterior à 0.3.17
        primeira = PORTAS['voz'] + c['portas']['ollama'] - PORTAS['ollama']
        c['portas']['voz'] = next((p for p in range(primeira, primeira + 1000, 100) if porta_livre(p)), primeira)
        gravar(CONFIG, c)
    return c


def necessarios(c):
    f = c['funcoes']
    ligados = {'ollama', 'autorizador', 'webui'}
    if f['gmail']:
        ligados.add('gmail')
    if f['navegador']:
        ligados.add('navegador')
    if perfil.ferramentas_windows(f):
        ligados.add('windows')
    if c['voz']['ligada']:
        ligados.add('voz')
    return ligados


def config_ligada():
    """A configuração do que está de pé: se a voz experimental falhou ao ligar, a conversa segue com o reconhecimento normal."""
    c = config()
    if LIGADO.exists() and 'voz' not in ler(LIGADO, {}):
        c['voz']['ligada'] = False
    return c


def pecas_voz(linguas):
    """Os idiomas escolhidos e os arquivos deles, com o nome no disco. O nome leva o começo do código verificador: existe, está certo."""
    v = ler(APP / 'voz.json')
    usadas = [{k: l[k] for k in ('id', 'codigo', 'modelo')} for l in v['linguas'] if l['id'] in linguas]
    nomes = v['sempre'] + (v['varias'] if len(usadas) > 1 else []) + sorted({l['modelo'] for l in usadas})
    return usadas, {n: v['arquivos'][n] | {'nome': v['arquivos'][n]['sha256'][:8] + '-' + n} for n in nomes}


def baixar_voz(linguas, progresso=None):
    """Baixa só o que falta, da origem oficial e com o código conferido."""
    usadas, arquivos = pecas_voz(linguas)
    if not usadas:
        raise Falha(t('voz.escolha'))
    pasta = PROG / 'voz'
    pasta.mkdir(parents=True, exist_ok=True)
    faltam = [a for a in arquivos.values() if not (pasta / a['nome']).exists()]
    total, feito = sum(a['tamanho'] for a in faltam), 0
    for a in faltam:
        for vez in range(4):
            partes, veio = [], 0
            try:
                with urllib.request.urlopen(a['url'], timeout=60) as r:
                    while parte := r.read(1 << 18):
                        partes.append(parte)
                        veio += len(parte)
                        if progresso:
                            with contextlib.suppress(OSError):
                                gravar(progresso, {'feito': feito + veio, 'total': total})
                dados = b''.join(partes)
                if hashlib.sha256(dados).hexdigest() != a['sha256']:
                    raise ValueError('sha256')
                break
            except (OSError, http.client.HTTPException, ValueError) as e:
                anotar(f'baixar-voz: {a["nome"]} {type(e).__name__} {e}')
                if vez == 3:
                    raise Falha(t('erro.internet'))
                time.sleep(3)
        feito += veio
        novo = pasta / (a['nome'] + '.novo')
        novo.write_bytes(gzip.decompress(dados) if a['url'].endswith('.gz') else dados)
        os.replace(novo, pasta / a['nome'])


def ambiente(fechado):
    """fechado=True: o programa acha que a pasta do usuário fica dentro da instalação, e nada vaza para fora dela."""
    temp = CASA / 'Temp'
    temp.mkdir(parents=True, exist_ok=True)
    # Variáveis destes programas que já existam no Windows do usuário não podem mudar a nossa instalação.
    prefixos = ('OLLAMA_', 'WEBUI_', 'HF_', 'PYTHON', 'WINDOWS_MCP', 'PLAYWRIGHT_', 'NODE_', 'UV_', 'RAG_', 'OPENAI_',
                'DEFAULT_', 'ENABLE_', 'TRANSFORMERS_', 'TOOL_', 'DATABASE_', 'VIRTUAL_ENV', 'LLAMA_', 'GGML_', 'AUDIO_', 'WHISPER_', 'CUDA_VISIBLE_', 'CUDA_DEVICE_')
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith(prefixos)}
    env.update(TEMP=str(temp), TMP=str(temp), PYTHONUTF8='1', PYTHONDONTWRITEBYTECODE='1', NO_PROXY='127.0.0.1,localhost')
    if fechado:
        local, roaming = CASA / 'AppData' / 'Local', CASA / 'AppData' / 'Roaming'
        local.mkdir(parents=True, exist_ok=True)
        roaming.mkdir(parents=True, exist_ok=True)
        env.update(USERPROFILE=str(CASA), HOME=str(CASA), LOCALAPPDATA=str(local), APPDATA=str(roaming))
        env.pop('HOMEDRIVE', None)
        env.pop('HOMEPATH', None)
    return env


def segredo():
    arquivo = DADOS / 'segredo'
    if not arquivo.exists():
        DADOS.mkdir(parents=True, exist_ok=True)
        arquivo.write_text(secrets.token_urlsafe(48), encoding='ascii')
    return arquivo.read_text(encoding='ascii').strip()


def convite():
    """O aviso discreto na conversa nova. Fechou uma vez, não volta: o navegador guarda o `id`, que por isso não muda.

    Sem link: o clique trocaria a conversa pela página, numa janela sem botão de voltar. O menu do ícone abre no navegador da pessoa."""
    if not ler(APP / 'versoes.json', {}).get('comunidade'):
        return []
    textos = {lingua: {'content': frase} for lingua, frase in TEXTOS['conversa.comunidade'].items()}
    return [{'id': 'pangloss-comunidade', 'type': 'info', 'content': textos[idioma()]['content'], 'i18n': textos, 'dismissible': True, 'timestamp': 0}]


def ambiente_webui(c):
    p, f = c['portas'], c['funcoes']
    params, meta = perfil.perfil(c)
    base = f'http://127.0.0.1:{p["webui"]}'
    nao = ('ENABLE_PERSISTENT_CONFIG', 'ENABLE_SIGNUP', 'ENABLE_OPENAI_API', 'ENABLE_CODE_EXECUTION',
           'ENABLE_CODE_INTERPRETER', 'ENABLE_TITLE_GENERATION', 'ENABLE_FOLLOW_UP_GENERATION', 'ENABLE_TAGS_GENERATION',
           'ENABLE_AUTOCOMPLETE_GENERATION', 'ENABLE_COMMUNITY_SHARING', 'ENABLE_IMAGE_GENERATION',
           'ENABLE_VERSION_UPDATE_CHECK', 'ENABLE_API_KEYS', 'ENABLE_MEMORIES', 'ENABLE_CHANNELS', 'ENABLE_CALENDAR',
           'ENABLE_AUTOMATIONS', 'EMBEDDING_MODEL_AUTO_UPDATE', 'EMBEDDING_MODEL_TRUST_REMOTE_CODE')
    env = ambiente(True)
    env.update({n: 'False' for n in nao})
    env.update(
        DATA_DIR=str(DADOS / 'openwebui'), STATIC_DIR=str(DADOS / 'openwebui-estatico'), WEBUI_SECRET_KEY=segredo(),
        # Vazio de propósito: com um endereço fixo, abrir pelo outro nome (localhost) derruba a ligação ao vivo sem parar.
        WEBUI_URL='', CORS_ALLOW_ORIGIN=f'{base};http://localhost:{p["webui"]}',
        OLLAMA_BASE_URL=f'http://127.0.0.1:{p["ollama"]}', DEFAULT_MODELS=c['modelo'], DEFAULT_LOCALE=LINGUAS[idioma()],
        WEBUI_BANNERS=json.dumps(convite()),
        MODEL_ORDER_LIST=json.dumps([c['modelo'] + '-rapido', c['modelo'], c['modelo'] + '-pensado']),
        DEFAULT_MODEL_PARAMS=json.dumps(params), DEFAULT_MODEL_METADATA=json.dumps(meta),
        TOOL_SERVER_CONNECTIONS=json.dumps(perfil.conexoes(f, p)), TOOL_OUTPUT_MAX_CHARS='12000',
        # Mudou a escolha de funções: a página que estiver aberta percebe e se recarrega sozinha.
        DEPLOYMENT_ID=hashlib.sha256(json.dumps([f, c['modelo']], sort_keys=True).encode()).hexdigest()[:12],
        ENABLE_WEB_SEARCH=str(f['busca']), WEB_SEARCH_ENGINE='duckduckgo', WEB_SEARCH_RESULT_COUNT='6',
        # O nome 'duckduckgo' é o da biblioteca ddgs, que pergunta a vários buscadores. Fora da lista: brave e startpage,
        # que nesta versão devolvem endereços quebrados. Sem o yandex, parte das buscas volta vazia.
        DDGS_BACKEND='duckduckgo,google,mojeek,yahoo,yandex,wikipedia',
        ENABLE_CONTEXT_COMPACTION='True', CONTEXT_COMPACTION_TOKEN_THRESHOLD=str(int(otimizar.em_vigor(c)['contexto'] * .7)),
        ENABLE_TOOL_PERMISSIONS='True', ENABLE_TOOL_PERMISSIONS_AUTO='True', TOOL_PERMISSIONS_AUTO_ENGINE='decisions',
        TOOL_PERMISSIONS_AUTO_DECISIONS_API_BASE_URL=f'http://127.0.0.1:{p["autorizador"]}',
        TOOL_PERMISSIONS_AUTO_DECISIONS_API_KEY='local', TOOL_PERMISSIONS_AUTO_DECISIONS_MODEL='regra-fixa',
        # Leitor de documentos já baixado na instalação: caminho completo, sem procurar na internet.
        RAG_EMBEDDING_MODEL=str(PROG / 'documentos' / 'all-MiniLM-L6-v2'),
        HF_HOME=str(DADOS / 'huggingface'), HF_HUB_DISABLE_TELEMETRY='1', DO_NOT_TRACK='1',
        ANONYMIZED_TELEMETRY='false', SCARF_NO_ANALYTICS='true')
    if c['voz']['ligada']:   # sem isto, vale o reconhecimento normal do Open WebUI (Whisper)
        env.update(AUDIO_STT_ENGINE='openai', AUDIO_STT_OPENAI_API_BASE_URL=f'http://127.0.0.1:{p["voz"]}/v1',
                   AUDIO_STT_OPENAI_API_KEY='local', AUDIO_STT_MODEL='tinyasr')
    return env


def comando(nome, c, folga=None):
    p = c['portas']
    porta = str(p[nome])
    py_webui = PROG / 'webui' / 'Scripts' / 'python.exe'
    if nome == 'ollama':
        env, vale = ambiente(True), otimizar.em_vigor(c)
        env.update(OLLAMA_HOST='127.0.0.1:' + porta, OLLAMA_MODELS=str(RAIZ / 'modelos'), OLLAMA_NUM_PARALLEL='1',
                   OLLAMA_CONTEXT_LENGTH=str(vale['contexto']), OLLAMA_FLASH_ATTENTION='1', OLLAMA_KV_CACHE_TYPE='q8_0',
                   OLLAMA_MAX_LOADED_MODELS='1', OLLAMA_NO_CLOUD='1',
                   OLLAMA_KEEP_ALIVE='1h')   # o normal são 5 minutos: cada pausa custava carregar tudo de novo
        env.update(otimizar.variaveis(vale, folga))
        return [PROG / 'ollama' / 'ollama.exe', 'serve'], env
    if nome == 'webui':
        return [PROG / 'webui' / 'Scripts' / 'open-webui.exe', 'serve', '--host', '127.0.0.1', '--port', porta], ambiente_webui(c)
    if nome == 'autorizador':
        return [py_webui, '-I', APP / 'autorizador.py', porta, DADOS / 'openwebui' / 'webui.db'], ambiente(True)
    if nome == 'voz':
        usadas, arquivos = pecas_voz(c['voz']['linguas'])
        opcoes = {'pasta': str(PROG / 'voz'), 'arquivos': {n: a['nome'] for n, a in arquivos.items()}, 'linguas': usadas}
        return [py_webui, '-I', APP / 'voz.py', porta, PROG / 'node' / 'node.exe', APP / 'voz.cjs', json.dumps(opcoes)], ambiente(True)
    if nome == 'gmail':
        # A cifra da senha é a da conta do Windows do usuário: precisa do ambiente normal.
        return [py_webui, '-I', APP / 'gmail.py', porta, DADOS / 'gmail.bin'], ambiente(False)
    if nome == 'navegador':
        saida = DADOS / 'navegador'
        saida.mkdir(parents=True, exist_ok=True)
        # O navegador do agente não alcança os próprios serviços do Pangloss.
        internos = [f'http://{h}:{n}' for n in p.values() for h in ('127.0.0.1', 'localhost')]
        opcoes = {'port': p[nome], 'cli': str(PROG / 'navegador' / 'node_modules' / '@playwright' / 'mcp' / 'cli.js'),
                  'browser': c.get('navegador', 'msedge'), 'headless': bool(c.get('navegador_oculto')),
                  'output_dir': str(saida), 'bloqueados': internos}
        return [PROG / 'node' / 'node.exe', APP / 'navegador.cjs', json.dumps(opcoes)], ambiente(False)
    if nome == 'windows':
        env = ambiente(False)
        env.update(ANONYMIZED_TELEMETRY='false', WINDOWS_MCP_EXCLUDE_PROCESSES='chrome.exe,msedge.exe,firefox.exe,explorer.exe')
        return [PROG / 'windows' / 'Scripts' / 'python.exe', '-I', '-m', 'windows_mcp', 'serve', '--transport', 'streamable-http', '--host',
                '127.0.0.1', '--port', porta, '--no-control', '--tools', ','.join(perfil.ferramentas_windows(c['funcoes']))], env
    raise Falha(t('servico.opcao', nome))


def vivo(info):
    return bool(info) and nascimento(info['pid']) == info['criado']


def ajustes(nome, c):
    """O que obriga a reiniciar: ligado com outra otimização, o motor precisa dela; e a conversa, do contexto e do rascunho dela."""
    if nome == 'voz':
        return sorted(a['nome'] for a in pecas_voz(c['voz']['linguas'])[1].values()) + sorted(c['voz']['linguas'])
    vale = otimizar.em_vigor(c)
    return vale if nome == 'ollama' else [vale['contexto'], vale.get('rascunho')] + ['voz'] * c['voz']['ligada'] if nome == 'webui' else None


def iniciar_um(nome, c, estado):
    porta = c['portas'][nome]
    if vivo(estado.get(nome)) and responde(nome, porta) and estado[nome].get('ajustes') == ajustes(nome, c):
        return
    subir(nome, c, estado)
    if nome == 'ollama' and otimizar.em_vigor(c).get('folga') == 'medida':
        # Os outros programas ocupam a placa de um jeito a cada dia: confere, e refaz a conta se for preciso.
        folga = otimizar.folga(sys.modules[__name__])
        if folga > otimizar.SOBRA + 300:
            subir(nome, c, estado, folga)


def subir(nome, c, estado, folga=None):
    porta = c['portas'][nome]
    if vivo(estado.get(nome)):
        parar_um(nome, estado)
    if not porta_livre(porta):
        raise Falha(t('servico.porta_em_uso', porta))
    args, env = comando(nome, c, folga)
    if not Path(args[0]).is_file():
        raise Falha(t('servico.falta', t('peca.' + nome)))
    REGISTRO.mkdir(exist_ok=True)
    si = subprocess.STARTUPINFO()
    si.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    # Registro só do último início; o Open WebUI não grava ali o texto das conversas.
    with open(REGISTRO / (nome + '.log'), 'wb') as log:
        proc = subprocess.Popen([str(a) for a in args], cwd=str(CASA), env=env, stdin=subprocess.DEVNULL, stdout=log,
                                stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NEW_CONSOLE, startupinfo=si)
    estado[nome] = {'pid': proc.pid, 'criado': nascimento(proc.pid), 'ajustes': ajustes(nome, c)}
    gravar(ESTADO, estado)
    fim = time.monotonic() + (420 if nome == 'webui' else 90)
    while time.monotonic() < fim:
        if responde(nome, porta):
            return
        if proc.poll() is not None:
            estado.pop(nome)
            gravar(ESTADO, estado)
            raise Falha(t('servico.fechou', t('peca.' + nome), REGISTRO / (nome + '.log')))
        time.sleep(.5)
    raise Falha(t('servico.demorou', t('peca.' + nome), REGISTRO / (nome + '.log')))


def parar_um(nome, estado):
    info = estado.get(nome)
    porta = config()['portas'][nome]
    if vivo(info):
        pid = info['pid']
        subprocess.run([sys.executable, '-I', str(Path(__file__).resolve()), '_sinal', str(pid)], capture_output=True,
                       timeout=20, creationflags=SEM_JANELA)
        fim = time.monotonic() + 15
        while vivo(info) and time.monotonic() < fim:
            time.sleep(.3)
        if vivo(info):
            subprocess.run(['taskkill', '/PID', str(pid), '/T', '/F'], capture_output=True, creationflags=SEM_JANELA)
            time.sleep(1)
        if vivo(info):
            raise Falha(t('servico.nao_parou', t('peca.' + nome)))
        # O programa abre processos filhos: só acabou quando a porta também foi solta.
        fim = time.monotonic() + 20
        while not porta_livre(porta) and time.monotonic() < fim:
            time.sleep(.3)
    if nome in estado:
        estado.pop(nome)
        gravar(ESTADO, estado)


def sinal(pid):
    """Pede para o programa fechar (Ctrl+Break), só no console próprio dele."""
    k32.FreeConsole()
    if not k32.AttachConsole(pid):
        return 1
    ignorar = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.DWORD)(lambda _: True)
    k32.SetConsoleCtrlHandler(ignorar, True)
    ok = k32.GenerateConsoleCtrlEvent(1, 0)
    time.sleep(.5)
    k32.FreeConsole()
    return 0 if ok else 1


def iniciar(c, estado, exigir_voz=False):
    if c['voz']['ligada']:
        try:
            baixar_voz(c['voz']['linguas'])   # uma versão nova do Pangloss pode trazer outra versão dos modelos
            iniciar_um('voz', c, estado)
        except (Falha, OSError) as e:
            if exigir_voz:
                raise
            # É experimental: com defeito, a conversa abre assim mesmo, com o reconhecimento normal.
            anotar(f'voz: {type(e).__name__} {e}')
            c = {**c, 'voz': {**c['voz'], 'ligada': False}}
    precisa = necessarios(c)
    for nome in reversed(ORDEM):
        if nome not in precisa:
            parar_um(nome, estado)
    for nome in ORDEM:
        if nome in precisa:
            iniciar_um(nome, c, estado)
    cadastrar_modelos(c)
    gravar(LIGADO, {n: endereco(n, c['portas'][n]) for n in ORDEM if n in precisa})


def vigiar():
    """Religa só o que caiu. Não faz nada se o usuário desligou ou se outra tarefa está em andamento."""
    c = config_ligada()

    def caidos():
        return [n for n in ORDEM if n in necessarios(c) and not responde(n, c['portas'][n])]
    # Programa vivo que não respondeu pode só estar ocupado: ganha dois minutos. O que já fechou não espera.
    for _ in range(24):
        if not LIGADO.exists() or not (lista := caidos()):
            return 0
        if not all(vivo(ler(ESTADO, {}).get(n)) for n in lista):
            break
        time.sleep(5)
    with trava(1):
        if not LIGADO.exists():
            return 0
        c, estado = config_ligada(), ler(ESTADO, {})
        for nome in caidos():
            with contextlib.suppress(OSError):   # o registro da queda, que o novo início apagaria
                shutil.copyfile(REGISTRO / (nome + '.log'), REGISTRO / (nome + '-caiu.log'))
            iniciar_um(nome, c, estado)
            if nome == 'webui':
                gravar_selo(c)
            anotar('religado: ' + nome)
            print(nome)
    return 0


def gravar_selo(c):
    """O aviso, na caixa de mensagem, de que a pesquisa aprofundada está ligada. O Open WebUI refaz o loader.js vazio a cada subida."""
    texto = ''
    if c['funcoes'].get('busca'):
        valores = {'NOME': t('pesquisa.nome'), 'SOBRE': t('pesquisa.sobre'), 'ICONE': pesquisa.Filter().icon, 'FILTRO': 'pangloss_pesquisa'}
        texto = (APP / 'selo.js').read_text(encoding='utf-8')
        for nome, valor in valores.items():
            texto = texto.replace(f"{nome} = ''", f'{nome} = {json.dumps(valor)}', 1)
    (DADOS / 'openwebui-estatico' / 'loader.js').write_text(texto, encoding='utf-8')


def cadastrar_modelos(c):
    """Grava as instruções no cadastro de cada modelo baixado.

    O Open WebUI aceita ferramentas e modo de permissão como padrão geral, mas só lê as instruções daqui.
    Um cadastro que o usuário tenha criado para o modelo não é alterado.
    """
    with pedir(f'http://127.0.0.1:{c["portas"]["ollama"]}/api/tags', espera=30) as r:
        modelos = [m['name'] for m in json.load(r).get('models', [])]
    fichas = {m['id']: m for m in ler(APP / 'modelos.json', [])}
    params, meta = perfil.perfil(c)

    def linha(m, modo=None, valor=None, padrao=True):
        f = fichas.get(m, {})
        recursos = {**meta['capabilities'], 'vision': not f.get('so_texto')}   # sem isso a conversa aceitaria uma imagem que o modelo não lê
        nome, sobre = f.get('nome', m), meta['description']
        if modo:
            nome, sobre = f'{nome} · {t("modo." + modo)}', t('modo.' + modo + '.sobre') + ' ' + sobre
        # O que a otimização deste modelo decidiu para cada pedido. Vai em custom_params, o lugar da página para opções que ela não conhece.
        extra = otimizar.opcoes(otimizar.em_vigor({**c, 'modelo': m}))
        proprios = {**params, 'custom_params': extra} if extra else params
        # O modo padrão usa o próprio nome do modelo: as conversas antigas continuam nele. Os outros apontam para o mesmo
        # modelo, então trocar de modo não baixa nem carrega nada de novo.
        return (m if padrao else f'{m}-{modo}', DONO, None if padrao else m, nome,
                json.dumps(proprios if padrao else {**proprios, 'think': valor}),
                json.dumps({**meta, 'description': f'{sobre}. {t("modelo.repouso")}', 'capabilities': recursos}), agora, agora)

    def linhas(m):
        raciocinio = None
        with contextlib.suppress(OSError, ValueError):   # sem a resposta, o modelo aparece uma vez só, como sempre
            raciocinio = ficha_motor(c, m).get('thinking')
        lista = perfil.modos(raciocinio)
        if not any(padrao for _, _, padrao in lista):
            return [linha(m)]
        return [linha(m, *modo) for modo in lista]

    agora = int(time.time())
    gravar_selo(c)
    with contextlib.closing(sqlite3.connect(DADOS / 'openwebui' / 'webui.db', timeout=15)) as banco, banco:
        banco.execute('delete from model where user_id=?', (DONO,))
        banco.executemany(
            'insert or ignore into model (id, user_id, base_model_id, name, params, meta, is_active, updated_at, created_at) '
            'values (?, ?, ?, ?, ?, ?, 1, ?, ?)',
            [x for m in modelos for x in linhas(m)])
        # A chave "Pesquisa aprofundada" do menu + da conversa. Sem a busca ligada ela não teria o que fazer.
        banco.execute('delete from function where user_id=?', (DONO,))
        if c['funcoes'].get('busca'):
            codigo = (APP / 'pesquisa.py').read_text(encoding='utf-8').replace(
                "INSTRUCOES = ''", 'INSTRUCOES = ' + repr(t('pesquisa.instrucoes')), 1).replace(
                "NOME = ''", 'NOME = ' + repr(t('pesquisa.nome')), 1)
            banco.execute(
                'insert or ignore into function (id, user_id, name, type, content, meta, is_active, is_global, updated_at, created_at) '
                'values (?, ?, ?, ?, ?, ?, 1, 1, ?, ?)',
                ('pangloss_pesquisa', DONO, t('pesquisa.nome'), 'filter', codigo,
                 json.dumps({'description': t('pesquisa.sobre'), 'manifest': {}}), agora, agora))


def placas():
    """As placas de vídeo que o motor reconheceu na última subida, pelo registro dele."""
    try:
        with open(REGISTRO / 'ollama.log', encoding='utf-8', errors='replace') as f:
            linhas = f.read(1_000_000).splitlines()
    except OSError:
        return []
    achadas = []
    for linha in linhas:
        if 'msg="inference compute"' in linha:
            d = {k: v.strip('"') for k, v in re.findall(r'(\w+)=("[^"]*"|\S+)', linha)}
            if d.get('library', 'cpu').lower() != 'cpu':
                achadas.append({'nome': d.get('description') or d.get('name', '?'), 'tipo': d['library'],
                                'total': d.get('total', '?'), 'livre': d.get('available', '?')})
    return achadas


def carregado(c):
    """O modelo que está na memória agora e quanto dele está na placa de vídeo (0 a 100), ou None."""
    with pedir(f'http://127.0.0.1:{c["portas"]["ollama"]}/api/ps', espera=5) as r:
        for m in json.load(r).get('models') or []:
            return m['name'], round(100 * m.get('size_vram', 0) / max(1, m['size']))
    return None


def gerar(c, corpo, espera):
    if corpo['model'] == c['modelo'] and (extra := otimizar.opcoes(otimizar.em_vigor(c))):
        corpo = {**corpo, 'options': {**corpo.get('options', {}), **extra}}
    return pedir(f'http://127.0.0.1:{c["portas"]["ollama"]}/api/generate', corpo, espera)


def ficha_motor(c, modelo):
    with pedir(f'http://127.0.0.1:{c["portas"]["ollama"]}/api/show', {'model': modelo}, 30) as r:
        return json.load(r)


def limite_modelo(c):
    """O maior contexto que o modelo aceita."""
    return max([v for k, v in ficha_motor(c, c['modelo']).get('model_info', {}).items() if k.endswith('.context_length')] or [0])


def adivinha(c):
    """O modelo vem com a adivinhação das palavras seguintes ligada?"""
    with contextlib.suppress(OSError, ValueError):
        return bool(re.search(r'(?m)^draft_num_predict\s+[1-9]', ficha_motor(c, c['modelo']).get('parameters') or ''))
    return False


ANDANDO = re.compile(r'^(slot +(launch_slot_|print_timing|operator\(\)|create_check|init_sampler)|srv +load_model)')
ACABOU = re.compile(r'^(slot +release|srv .*all slots are idle|\[GIN\].*POST +"/api/(chat|generate)")')


def respondendo(c, estado):
    """O motor está no meio de uma resposta? Quem conta é o registro dele: não há outra forma de perguntar."""
    if not vivo(estado.get('ollama')):
        return False   # um registro antigo pode ter parado no meio
    for linha in reversed(final('ollama.log', 400)):
        if ACABOU.match(linha):
            return False
        if ANDANDO.match(linha):
            return True
    return False


def esperar_vez(c, estado):
    """Otimizar reinicia o motor e cortaria a resposta. Olha algumas vezes: entre um passo e outro com ferramentas há uma pausa curta."""
    for vez in range(4 if vivo(estado.get('ollama')) else 0):
        if vez:
            time.sleep(2)
        if respondendo(c, estado):
            raise Falha(t('otim.respondendo'))


def ignorou_integrada():
    """O motor achou uma placa integrada e não a usou, que é o padrão dele."""
    with contextlib.suppress(OSError):
        return 'dropping integrated GPU' in (REGISTRO / 'ollama.log').read_text('utf-8', 'replace')


def versao_motor():
    return ler(APP / 'versoes.json', {}).get('baixar', {}).get('ollama', {}).get('versao')


def otimizar_tudo(c, estado, modelo, se_precisar):
    """Acha o modo mais rápido para o modelo e guarda. A conversa só volta com o que já funcionou; se nada der certo, fica como estava."""
    alvo = {**c, 'modelo': modelo}
    if se_precisar and not otimizar.precisa(alvo, versao_motor()):
        return
    esperar_vez(c, estado)
    try:
        c.setdefault('otimizado', {})[modelo] = otimizar.rodar(sys.modules[__name__], alvo, estado)
        gravar(CONFIG, c)
    except Exception as e:
        if not se_precisar:
            raise
        anotar(f'otimizar: {type(e).__name__} {e}')   # é um passo da instalação ou da troca de modelo: não pode impedir o resto
    finally:
        # Desligado na hora, fica desligado: ele só subiu para medir.
        if LIGADO.exists():
            iniciar(config(), estado)
        else:
            parar_um('ollama', estado)


def frase_placa(c, curta=False):
    """Uma linha para a tela: a placa de vídeo está em uso? Vazio com o programa desligado. A curta, sem o nome dela, é a do menu."""
    try:
        atual = carregado(c)
    except (OSError, ValueError, KeyError):
        return ''
    nomes, vale = ' + '.join(dict.fromkeys(p['nome'] for p in placas())), otimizar.em_vigor(c)
    if vale.get('modo') == 'processador':
        qual = 'sem_uso'   # escolha da medição: neste computador o processador sozinho foi mais rápido
    elif not nomes:
        qual = 'nenhuma'
    elif not atual:
        qual = 'pronta'
    elif vale.get('folga') == 'tudo':
        qual = 'contas'
    else:
        qual = 'sem_uso' if atual[1] < 1 else 'inteira' if atual[1] >= 99 else 'parte'
    return t(('placa.curta.' if curta else 'placa.') + qual, *([atual[1] if atual else 0] if curta else [nomes, atual[1] if atual else 0]))


def limpar(texto, c):
    """Tira do diagnóstico o que identifica a pessoa: pastas dela, nome de usuário e do computador, e-mails e buscas."""
    trocas = [(str(RAIZ), '<pangloss>'), (c.get('pasta_drive'), '<drive>'), (c.get('pasta_trabalho'), '<work>'), (str(Path.home()), '<home>')]
    for de, para in sorted((x for x in trocas if x[0] and len(x[0]) > 3), key=lambda x: -len(x[0])):
        for forma in {de.replace('\\', '\\\\'), de, de.replace('\\', '/')}:
            texto = re.sub(re.escape(forma), lambda _: para, texto, flags=re.I)
    texto = re.sub(r'(?i)([a-z]:[\\/]+users[\\/]+)[^\\/\r\n"\']+', r'\1<user>', texto)
    for de, para in ((os.environ.get('USERNAME'), '<user>'), (os.environ.get('COMPUTERNAME'), '<computer>')):
        if de and len(de) > 1:
            texto = re.sub(r'(?i)(?<!\w)' + re.escape(de) + r'(?!\w)', para, texto)
    texto = re.sub(r'[\w.+-]+@[\w-]+\.[\w.-]+', '<e-mail>', texto)
    texto = re.sub(r'<(home|drive|work)>[\\/]+(?!AppData)[^"\'\r\n]*', r'<\1>\\...', texto)   # nomes de arquivos da pessoa
    return re.sub(r'(https?://[^\s?"\']+)\?[^\s"\']+', r'\1?...', texto)


def final(nome, quantas, filtro=None, menos=None):
    """As últimas linhas de um registro, sem cores e sem linhas enormes."""
    try:
        with open(REGISTRO / nome, 'rb') as f:
            f.seek(max(0, f.seek(0, 2) - 2_000_000))
            linhas = f.read().decode('utf-8', 'replace').splitlines()
    except OSError:
        return []
    linhas = [re.sub(r'\x1b\[[0-9;]*m', '', x).strip()[:300] for x in linhas]
    return [x for x in linhas if x and (not filtro or re.search(filtro, x)) and not (menos and re.search(menos, x))][-quantas:]


def diagnostico(medir=True):
    """Resumo da última subida para o desenvolvedor. Vai para a tela; quem decide enviar é a pessoa.

    Não leva conversas, senhas nem nomes de arquivos. Do navegador, dos arquivos, do terminal e do Gmail só diz se estão de pé
    e o tipo do erro, porque o registro deles pode citar o que a pessoa estava fazendo. Em inglês, para ser igual em toda parte.
    """
    c, estado = config(), ler(ESTADO, {})
    versao = ler(APP / 'versoes.json', {})
    raiz = str(RAIZ)
    disco = shutil.disk_usage(RAIZ)
    precisa = [n for n in ORDEM if n in necessarios(c)]
    de_pe = {n: vivo(estado.get(n)) and responde(n, c['portas'][n]) for n in precisa}
    linhas = [
        f'Pangloss {versao.get("produto")}, {idioma()}, ' + ('on' if LIGADO.exists() else 'off'),
        f'Folder: {len(raiz)} characters, ' + ('plain' if raiz.isascii() and ' ' not in raiz else 'with spaces or accents')
        + f', {disco.free // 2**30} GB free',
        'Parts: ' + ', '.join(n + (' ok' if de_pe[n] else ' DOWN') for n in precisa),
        'Features: ' + (', '.join(f for f in FUNCOES if c['funcoes'][f]) or 'none'),
        'Voice: ' + ('TinyASR (experimental), ' + ' '.join(c['voz']['linguas']) if c['voz']['ligada'] else 'Whisper'),
        f'Model: {c["modelo"]}, context {otimizar.em_vigor(c)["contexto"]}',
        'Engine sees: ' + ('; '.join(f'{p["nome"]} ({p["tipo"]}, {p["total"]}, {p["livre"]} free)' for p in placas()) or 'no graphics card')]
    o = c.get('otimizado', {}).get(c['modelo'])
    if o:
        linhas.append(f'Optimized: {o["em"]}, {o["levou"]} s, ' + ('' if otimizar.feito(c) else 'NO LONGER VALID, ')
                      + f'{json.dumps(o["ajustes"])}, context {o["contexto"]}, {o["antes"]} -> {o["resposta"]} tokens/s')
        linhas.append('Tried (answer/reading tokens/s, share on card): ' + '; '.join(o['provas']))
    else:
        linhas.append('Optimized: never')
    na_bateria, economia = otimizar.energia()
    total, livre = otimizar.memoria()
    linhas.append(f'Power: {"battery" if na_bateria else "plugged in"}{", battery saver" if economia else ""}. '
                  f'Memory: {total:.0f} GB, {livre:.1f} free. Cores: {"/".join(map(str, otimizar.nucleos()))}')
    if de_pe['ollama'] and medir:
        try:
            antes = carregado(c)
            m = otimizar.medir(lambda corpo, espera: gerar(c, corpo, espera), antes[0] if antes else c['modelo'], prazo=150)
            linhas.append(f'Speed: {m["resposta"]:.1f} tokens/s, reads {m["leitura"]:.0f} tokens/s, loaded in {m["carga"]:.1f} s'
                          + (f'. Waited {m["espera"]:.0f} s for another answer to finish' if m['espera'] > 2 else ''))
            if m['placa']:
                linhas.append('Card during the test: ' + ', '.join(f'{k} {v:.0f}' for k, v in m['placa'].items() if v is not None))
        except TimeoutError as e:
            linhas.append(f'Speed test failed: {e}. The engine was busy with another answer or is stuck')
        except (OSError, ValueError, KeyError) as e:
            corpo = e.read().decode('utf-8', 'replace') if isinstance(e, urllib.error.HTTPError) else ''
            linhas.append(f'Speed test failed: {type(e).__name__} {e} {corpo}'[:300])
    if de_pe['ollama']:
        with contextlib.suppress(OSError, ValueError, KeyError):   # mesmo sem a velocidade, dá para saber onde o modelo ficou
            agora = carregado(c)
            linhas.append(f'Graphics card holds: {agora[1]}% of {agora[0]}' if agora else 'Graphics card holds: no model loaded')

    def bloco(titulo, texto):
        if texto:
            linhas.extend(['', f'[{titulo}]', *texto])
    erro = r'(?i)\berror\b|exception|traceback|critical|fatal|panic'
    so_tipo = r'^[\w.]*(Error|Exception)\b'
    for n in precisa:
        if not de_pe[n] and n in ('ollama', 'webui', 'autorizador'):
            bloco(n + ' is down', final(n + '.log', 8, menos='server config'))
    bloco('services', final('servicos.log', 12))
    bloco('ollama', [re.sub(r'^time=\S+ ', '', x) for x in final('ollama.log', 10, r'level=(WARN|ERROR)|offload|panic', 'server config')])
    if de_pe['webui']:
        bloco('webui', final('webui.log', 8, erro))
    for n in ('ollama', 'webui', 'autorizador'):
        bloco(n + ' crashed before', final(n + '-caiu.log', 5, erro, 'server config'))
    for n in ('navegador', 'windows', 'gmail', 'voz'):
        bloco(n, [re.match(so_tipo, x)[0] for a in (n + '-caiu.log', n + '.log') for x in final(a, 2, so_tipo)])
    bloco('installation', final('instalacao.log', 8))
    return limpar('\n'.join(linhas), c)


def desempenho(medir):
    """Os números da janela de desempenho: os da última otimização ou, com `medir`, os de agora."""
    c = config()
    vale, o = otimizar.em_vigor(c), otimizar.feito(c)
    # Uma medição pedida depois vale mais que a da otimização, enquanto o modelo e os ajustes forem os mesmos.
    marca = [c['modelo'], vale['contexto'], otimizar.assinatura(), o['em'] if o else None]
    ultima = ler(MEDIDA, {})
    if ultima.get('marca') == marca:
        o = ultima
    ficha = next((f for f in ler(APP / 'modelos.json', []) if f['id'] == c['modelo']), {})
    d = {'modelo': ficha.get('nome', c['modelo']), 'contexto': vale['contexto'], 'ligada': responde('ollama', c['portas']['ollama'])}
    if medir:
        if not d['ligada']:
            raise Falha(t('desemp.desligado'))
        try:
            estava = carregado(c)
            if estava and estava[0] == c['modelo'] and not (o or {}).get('carga'):
                # Medições antigas não guardavam o tempo de carregar: tira o modelo da memória para medi-lo também.
                with gerar(c, {'model': c['modelo'], 'keep_alive': 0}, 150) as r:
                    r.read()
                for _ in range(40):
                    if not (estava := carregado(c)):
                        break
                    time.sleep(.25)
            m = otimizar.medir(lambda corpo, espera: gerar(c, corpo, espera), c['modelo'], prazo=150)
            agora = carregado(c)
        except (OSError, ValueError, KeyError) as e:
            anotar(f'desempenho: {type(e).__name__} {e}')
            raise Falha(t('desemp.falhou'))
        # Se o modelo já estava na memória, o tempo de carregar que vale é o que foi medido antes.
        carga = (o or {}).get('carga') if estava and estava[0] == c['modelo'] else round(m['carga'], 1)
        o = {**m, **otimizar.condicoes(m), 'carga': carga, 'parte': agora[1] if agora else 0, 'viu': bool(placas()), 'em': time.strftime('%Y-%m-%d %H:%M')}
        with contextlib.suppress(OSError):
            gravar(MEDIDA, {**o, 'marca': marca})
    if o:
        d.update(resposta=otimizar.numero(o['resposta']), leitura=otimizar.numero(o['leitura']), em=o['em'],
                 onde=otimizar.onde(o['parte'], vale.get('modo'), o['viu']),
                 # Os mesmos números sem a escrita de cada língua, para a tela de compartilhar. O que falta ficou sem medir.
                 cru={'resposta': round(o['resposta'], 1), 'leitura': round(o['leitura']), 'bits': ficha.get('bits'),
                      **{k: o.get(k) for k in ('parte', 'carga', 'watts', 'temperatura', 'freio', 'bateria', 'economia')}})
    return d


def parar(estado):
    LIGADO.unlink(missing_ok=True)   # primeiro: assim nada é religado no meio
    for nome in reversed(ORDEM):
        parar_um(nome, estado)


def configurar(mudancas, estado):
    """Aplica as escolhas do painel e reinicia só o que depende delas."""
    c = config()
    permissao = c['ajudar']
    c['ajudar'] = bool(mudancas.get('ajudar', permissao))   # antes da comparação: mudar só isto não reinicia nada
    antes = json.dumps(c, sort_keys=True)
    voltar = json.loads(antes)
    estava = vivo(estado.get('webui'))
    for f, v in mudancas.get('funcoes', {}).items():
        if f not in FUNCOES:
            raise Falha(t('servico.opcao', f))
        c['funcoes'][f] = bool(v)
    for campo in ('modelo', 'contexto', 'pasta_trabalho', 'pasta_drive', 'navegador', 'navegador_oculto'):
        if campo in mudancas:
            c[campo] = mudancas[campo]
    if 'voz' in mudancas:
        conhecidas = [l['id'] for l in ler(APP / 'voz.json')['linguas']]
        c['voz'] = {'ligada': bool(mudancas['voz'].get('ligada')), 'linguas': [l for l in conhecidas if l in mudancas['voz'].get('linguas', [])]}
        if c['voz']['ligada'] and not c['voz']['linguas']:
            raise Falha(t('voz.escolha'))
    escolheu = c.get('escolhido')
    if c['funcoes']['drive'] and not Path(c['pasta_drive'] or '?').is_dir():
        raise Falha(t('servico.pasta_drive'))
    mudou = json.dumps(c, sort_keys=True) != antes
    c['escolhido'] = True   # a conversa só abre depois que o usuário salvou as funções uma vez
    if mudou or not escolheu or c['ajudar'] != permissao:
        gravar(CONFIG, c)
    if not mudou:
        return
    if estava:
        depende = ('webui', 'windows', 'ollama' if 'contexto' in mudancas else 'navegador')
        try:
            for nome in depende:
                parar_um(nome, estado)
            iniciar(c, estado, exigir_voz=c['voz'] != voltar['voz'])
        except Falha as e:
            # Uma função com defeito não pode deixar a pessoa sem a conversa.
            gravar(CONFIG, voltar)
            for nome in depende:
                parar_um(nome, estado)
            iniciar(voltar, estado)
            raise Falha(t('servico.voltei', e))


def baixar_modelo(c, estado, progresso, modelo):
    iniciar_um('ollama', c, estado)
    base = f'http://127.0.0.1:{c["portas"]["ollama"]}'
    with pedir(base + '/api/tags', espera=30) as r:
        if any(m['name'] == modelo for m in json.load(r).get('models', [])):
            return
    falhas, maior, motivo, mostrado = 0, (0, 0), '', 0
    while falhas < 8:   # o Ollama continua de onde parou; só desiste depois de 8 falhas seguidas sem avançar
        try:
            with pedir(base + '/api/pull', {'model': modelo}, espera=120) as r:
                for linha in r:
                    d = json.loads(linha)
                    if 'error' in d:
                        motivo = str(d['error'])
                        if definitivo(motivo):
                            falhas = 8
                        break
                    if d.get('total'):
                        agora = (d['total'], d.get('completed', 0))
                        if agora > maior:
                            falhas, maior = 0, agora
                        if time.monotonic() - mostrado > .5:
                            mostrado = time.monotonic()
                            # O andamento é só para mostrar: nunca pode parar o download.
                            with contextlib.suppress(OSError):
                                gravar(progresso, {'feito': agora[1], 'total': agora[0]})
                    if d.get('status') == 'success':
                        return
        except (OSError, http.client.HTTPException, ValueError) as e:
            motivo = str(e) or type(e).__name__
        falhas += 1
        time.sleep(3)
    anotar('baixar-modelo: ' + motivo)
    if definitivo(motivo):
        raise Falha(t(definitivo(motivo), modelo))
    raise Falha(t('erro.servidor' if re.search(r'\b(429|5\d\d)\b', motivo) else 'erro.internet'))


def definitivo(motivo):
    """Texto para um erro que esperar não resolve, ou None."""
    motivo = motivo.lower()
    if any(m in motivo for m in ('not enough space', 'no space left', 'disk is full')):
        return 'erro.disco_cheio'
    return 'servico.modelo_nao_existe' if 'file does not exist' in motivo else None


def anotar(texto):
    """Guarda o detalhe técnico, que não aparece na tela."""
    with contextlib.suppress(OSError):
        REGISTRO.mkdir(exist_ok=True)
        with open(REGISTRO / 'servicos.log', 'a', encoding='utf-8') as f:
            f.write(time.strftime('%Y-%m-%d %H:%M:%S ') + texto + '\n')


@contextlib.contextmanager
def trava(vezes=60):
    DADOS.mkdir(parents=True, exist_ok=True)
    with open(DADOS / 'trava', 'a+b') as f:
        f.seek(0)
        for _ in range(vezes):
            try:
                msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
                break
            except OSError:
                if vezes > 1:
                    time.sleep(1)
        else:
            raise Ocupado(t('servico.ocupado'))
        yield


def main(args):
    acao = args[0]
    if acao == '_sinal':
        return sinal(int(args[1]))
    if acao == 'estado':
        c, estado = config(), ler(ESTADO, {})
        print(json.dumps({'config': c, 'necessarios': sorted(necessarios(c) - {'voz'}),
                          'servicos': {n: vivo(estado.get(n)) and responde(n, c['portas'][n]) for n in ORDEM},
                          'placa': frase_placa(c), 'velocidade': otimizar.frase(c)}))
        return 0
    if acao == 'placa':
        print(frase_placa(config(), 'curta' in args))
        return 0
    if acao == 'diagnostico':
        print(diagnostico('sem-medir' not in args))
        return 0
    if acao == 'desempenho':
        print(json.dumps(desempenho('medir' in args)))
        return 0
    if acao == 'vigiar':
        return vigiar()
    with trava():
        estado = ler(ESTADO, {})
        if acao == 'iniciar':
            iniciar(config(), estado)
        elif acao == 'parar':
            parar(estado)
        elif acao == 'configurar':
            configurar(ler(Path(args[1]), {}), estado)
        elif acao == 'baixar-modelo':
            c = config()
            baixar_modelo(c, estado, Path(args[1]), args[2] if len(args) > 2 else c['modelo'])
        elif acao == 'baixar-voz':
            baixar_voz(args[2:], Path(args[1]))
        elif acao == 'otimizar':
            c = config()
            modelo = next((a for a in args[1:] if not a.startswith('--')), c['modelo'])
            otimizar_tudo(c, estado, modelo, '--se-precisar' in args)
            print(otimizar.frase({**c, 'modelo': modelo}))
        else:
            raise Falha(t('servico.opcao', acao))
    return 0


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    sys.stderr.reconfigure(encoding='utf-8')
    try:
        sys.exit(main(sys.argv[1:]))
    except Falha as e:
        print(e, file=sys.stderr)
        sys.exit(3 if isinstance(e, Ocupado) else 1)
    except Exception as e:
        anotar(traceback.format_exc())
        cheio = isinstance(e, OSError) and (e.errno == errno.ENOSPC or getattr(e, 'winerror', 0) == 112)
        print(t('erro.disco_cheio') if cheio else t('erro.inesperado', REGISTRO / 'servicos.log'), file=sys.stderr)
        sys.exit(1)
