"""Mede, neste computador, como o motor roda o modelo mais rápido, e guarda a escolha. Só biblioteca padrão do Python.

Nada é adivinhado pelo nome da placa: cada candidato é ligado de verdade e cronometrado. O modelo não muda, nem o Windows,
nem o driver; o que depender disso vira um aviso para a pessoa decidir. Quem chama é servicos.py, que passa a si mesmo em `s`.
"""
import ctypes, http.client, json, os, random, re, subprocess, threading, time, urllib.error, winreg
from ctypes import wintypes
from pathlib import Path

from textos import TEXTOS, idioma, t

REGRA = 2                      # aumentar quando a escolha mudar: quem já otimizou é otimizado de novo na atualização
NAO_COMECAR, POR_VEZ = 135, 45   # segundos: depois do primeiro, nenhum candidato novo; e o limite de cada medição
MENOR_CONTEXTO, MAIOR_CONTEXTO = 16384, 65536
SOBRA = 512                    # MiB livres na placa, para a tela e os outros programas
GANHO = 1.1                    # só troca por algo ao menos 10% mais rápido: menos que isso é ruído da medição
RAPIDO = 15                    # tokens por segundo a partir dos quais não vale a pena procurar outro modo
DE_VERDADE = re.compile('NVIDIA|AMD|Radeon|Intel|Qualcomm|Adreno', re.I)   # a tela remota e as virtuais também se registram como placa
SEM_JANELA = 0x08000000
# A medição lê frases de verdade (as da própria tela) e pede uma explicação, como numa conversa. Texto repetido engana: alguns modelos
# adivinham as palavras seguintes, acertam tudo o que se repete e parecem muito mais rápidos do que são.
LETRAS = 4.5                   # por token, em média: só para escolher o tamanho do teste
LEITURA = ' '.join(x['en'] for x in TEXTOS.values())
PEDIDO = '\n\nThe notes above come from a computer program; you do not need them. Now explain to a curious teenager, in several paragraphs, {}.'
ASSUNTOS = ('how a bakery turns flour into bread', 'why the sea has tides', 'how a city keeps its water clean', 'why old bridges needed arches')


# ---- O computador

class Energia(ctypes.Structure):
    _fields_ = [('tomada', ctypes.c_ubyte), ('bateria', ctypes.c_ubyte), ('carga', ctypes.c_ubyte), ('economia', ctypes.c_ubyte),
                ('resta', wintypes.DWORD), ('cheia', wintypes.DWORD)]


class Memoria(ctypes.Structure):
    _fields_ = [('tamanho', wintypes.DWORD), ('uso', wintypes.DWORD)] + [(n, ctypes.c_ulonglong) for n in (
        'total', 'livre', 'pagina_total', 'pagina_livre', 'virtual_total', 'virtual_livre', 'extra')]


def energia():
    """(na bateria, economia de energia ligada)"""
    e = Energia()
    if not ctypes.windll.kernel32.GetSystemPowerStatus(ctypes.byref(e)):
        return False, False
    return e.tomada == 0, e.economia == 1


def memoria():
    """Memória do computador em GiB: (total, livre)."""
    m = Memoria()
    m.tamanho = ctypes.sizeof(m)
    ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
    return m.total / 2**30, m.livre / 2**30


def nucleos():
    """Núcleos de verdade, sem contar os virtuais: (todos, só os rápidos)."""
    tamanho = wintypes.DWORD(0)
    pedir = ctypes.windll.kernel32.GetLogicalProcessorInformationEx
    pedir(0, None, ctypes.byref(tamanho))
    dados = ctypes.create_string_buffer(tamanho.value)
    if not tamanho.value or not pedir(0, dados, ctypes.byref(tamanho)):
        return 0, 0
    classes, i = [], 0
    while i < tamanho.value:
        classes.append(dados.raw[i + 9])   # EfficiencyClass: maior é mais rápido
        i += int.from_bytes(dados.raw[i + 4:i + 8], 'little')
    return len(classes), classes.count(max(classes))


def assinatura():
    """As placas que o Windows registra e a memória. Mudou, a otimização antiga deixa de valer."""
    nomes = set()
    raiz = r'SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    for i in range(32):
        try:
            with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, f'{raiz}\\{i:04}') as k:
                nomes.add(winreg.QueryValueEx(k, 'DriverDesc')[0])
        except OSError:
            continue
    return ' + '.join(sorted(filter(DE_VERDADE.search, nomes))) + f' | {round(memoria()[0])} GB'


def presentes():
    """As placas que estão no computador agora, pelo nome."""
    try:
        r = subprocess.run([str(Path(os.environ.get('SystemRoot', r'C:\Windows')) / r'System32\WindowsPowerShell\v1.0\powershell.exe'), '-NoProfile',
                            '-Command', '(Get-CimInstance Win32_VideoController).Name'], capture_output=True, text=True, errors='replace',
                           timeout=20, creationflags=SEM_JANELA)
        return [x.strip() for x in r.stdout.splitlines() if DE_VERDADE.search(x)]
    except (OSError, subprocess.SubprocessError):
        return []


FREADA = 0xE8   # calor, falta de energia ou freio da própria placa
CAMPOS = ('memory.total', 'memory.free', 'clocks.sm', 'clocks.max.sm', 'power.draw', 'enforced.power.limit', 'temperature.gpu',
          'clocks_throttle_reasons.active', 'utilization.gpu')


def nvidia():
    """O que o driver da NVIDIA diz da placa agora, ou None. Com mais de uma placa também é None: não dá para saber de qual se fala.

    É a única conta certa da memória livre: no Windows, a que o motor recebe ignora o que os outros programas estão usando.
    """
    try:
        r = subprocess.run([str(Path(os.environ.get('SystemRoot', r'C:\Windows')) / r'System32\nvidia-smi.exe'), '--query-gpu=' + ','.join(CAMPOS),
                            '--format=csv,noheader,nounits'], capture_output=True, text=True, errors='replace', timeout=10, creationflags=SEM_JANELA)
    except (OSError, subprocess.SubprocessError):
        return None
    linhas = [x for x in r.stdout.splitlines() if x.strip()]
    if r.returncode or len(linhas) != 1:
        return None

    def numero(x):
        try:
            return float(int(x, 16)) if x.startswith('0x') else float(x)
        except ValueError:
            return None
    d = dict(zip(CAMPOS, (numero(x.strip()) for x in linhas[0].split(','))))
    return d if d.get('memory.free') is not None and d.get('memory.total') else None


def megas(texto):
    """'5.5 GiB' em MiB."""
    m = re.match(r'([\d.]+)\s*([KMGT]?)i?B', texto or '')
    return float(m[1]) * {'': 2**-20, 'K': 2**-10, 'M': 1, 'G': 1024, 'T': 2**20}[m[2]] if m else 0


# ---- A escolha guardada

def feito(c):
    """O resultado guardado para o modelo atual, se ainda valer para este computador."""
    o = c.get('otimizado', {}).get(c['modelo'])
    return o if o and o.get('assinatura') == assinatura() and o.get('comum') == c['contexto'] else None


def precisa(c, motor):
    o = feito(c)
    return not o or o.get('regra') != REGRA or o.get('motor') != motor


def em_vigor(c):
    """O que está valendo para o motor: o contexto e os ajustes."""
    o = feito(c)
    return {'contexto': o['contexto'], **o['ajustes']} if o else {'contexto': c['contexto']}


def variaveis(v, folga=None):
    """Os ajustes na forma que o motor entende."""
    env = {}
    if v.get('folga') == 'tudo':
        env['LLAMA_ARG_FIT_TARGET'] = '1000000'   # nada do modelo fica na placa; ela só ajuda nas contas
    elif v.get('folga'):
        env['LLAMA_ARG_FIT_TARGET'] = str(folga or SOBRA)
    if v.get('nucleos'):
        env['LLAMA_ARG_THREADS'] = str(v['nucleos'])
    if v.get('memoria'):
        env['OLLAMA_KV_CACHE_TYPE'] = v['memoria']
    # O 'rascunho' não está aqui: é uma opção de cada pedido, não do motor.
    env.update({'processador': {'OLLAMA_LLM_LIBRARY': 'cpu'}, 'vulkan': {'CUDA_VISIBLE_DEVICES': '-1'},
                'integrada': {'OLLAMA_IGPU_ENABLE': '1'}}.get(v.get('modo'), {}))
    return env


def opcoes(v):
    """Os ajustes que vão em cada pedido. Têm de ser iguais em todos: quando mudam, o motor carrega o modelo outra vez."""
    return {'draft_num_predict': v['rascunho']} if 'rascunho' in v else {}


def folga(s):
    """Quanto pedir para o motor deixar livre: a nossa sobra mais o tanto que ele acha livre e não está. Com o motor ligado e vazio."""
    fim = time.monotonic() + 15
    while not (vistas := s.placas()) and time.monotonic() < fim:
        time.sleep(.5)
    real = nvidia()
    if len(vistas) != 1 or vistas[0]['tipo'].upper() != 'CUDA' or not real:
        return SOBRA
    return SOBRA + max(0, round(megas(vistas[0]['livre']) - real['memory.free']))


# ---- A medição

def gerar(pedir, modelo, leitura, respostas, prazo):
    """Um pedido cronometrado; `pedir(corpo, prazo)` fala com o motor. Se passar do prazo, vale o que deu para ver até ali."""
    # O número no começo impede o motor de aproveitar a leitura do teste anterior.
    texto = f'{random.random()} ' + LEITURA[:int(leitura * LETRAS)] + PEDIDO.format(random.choice(ASSUNTOS))
    corpo = {'model': modelo, 'prompt': texto, 'options': {'num_predict': respostas}}
    inicio, primeiro, quantos = time.monotonic(), None, 0
    try:
        with pedir(corpo, prazo) as r:
            for linha in r:
                m, agora = json.loads(linha), time.monotonic()
                if 'error' in m:
                    raise ValueError(m['error'])
                if m.get('done'):
                    soma = sum(m.get(k, 0) for k in ('load_duration', 'prompt_eval_duration', 'eval_duration'))
                    return {'espera': max(0, m.get('total_duration', 0) - soma) / 1e9,
                            'leitura': m.get('prompt_eval_count', 0) / max(1, m.get('prompt_eval_duration', 0)) * 1e9,
                            'resposta': m.get('eval_count', 0) / max(1, m.get('eval_duration', 0)) * 1e9}
                primeiro, quantos = primeiro or agora, quantos + 1
                if agora - inicio > prazo:
                    break
    except TimeoutError:
        pass
    if quantos < 3:
        raise TimeoutError(f'no answer in {prazo:.0f} s')
    return {'espera': 0, 'leitura': len(texto) / LETRAS / (primeiro - inicio), 'resposta': (quantos - 1) / (time.monotonic() - primeiro)}


def medir(pedir, modelo, tamanho=None, prazo=POR_VEZ):
    """Carrega, aquece com um pedido curto e depois mede. `tamanho` repete o mesmo teste em todos os candidatos."""
    inicio = time.monotonic()
    with pedir({'model': modelo}, prazo) as r:   # à parte: o que demora por causa do disco não conta como lentidão da resposta
        r.read()
    carga = time.monotonic() - inicio
    antes = gerar(pedir, modelo, 60, 8, POR_VEZ)
    tamanho = tamanho or (int(min(1200, max(60, antes['leitura'] * 4))), int(min(128, max(16, antes['resposta'] * 5))))
    visto, chega = [], threading.Event()

    def olhar():
        while (d := nvidia()) and (visto.append(d) or not chega.wait(.7)):
            pass
    olho = threading.Thread(target=olhar, daemon=True)
    olho.start()
    try:
        m = gerar(pedir, modelo, *tamanho, 25)
    finally:
        chega.set()
        olho.join(12)
    # A pior memória livre e o momento de mais trabalho são os que contam a história.
    m['placa'] = {**max(visto, key=lambda d: d['utilization.gpu'] or 0), 'memory.free': min(d['memory.free'] for d in visto)} if visto else None
    return {**m, 'carga': carga, 'espera': antes['espera'], 'tamanho': tamanho}


def condicoes(m):
    """Em que condições a medição foi feita. None no que não deu para saber."""
    p = m['placa'] or {}
    freio = p.get('clocks_throttle_reasons.active')
    bateria, economia = energia()
    return {'watts': p.get('enforced.power.limit'), 'temperatura': p.get('temperature.gpu'),
            'freio': None if freio is None else bool(int(freio) & FREADA), 'bateria': bateria, 'economia': economia}


def nota(m):
    """Segundos de uma pergunta comum: ler 1500 tokens e responder 300. Menor é melhor."""
    return 1500 / max(.01, m['leitura']) + 300 / max(.01, m['resposta'])


def rodar(s, c, estado):
    """Prova os candidatos, do mais simples ao mais específico, e devolve o que guardar. Leva de meio minuto a uns três minutos."""
    modelo, comum, inicio = c['modelo'], c['contexto'], time.monotonic()
    marca = {'regra': REGRA, 'assinatura': assinatura(), 'motor': s.versao_motor(), 'comum': comum}
    provas, tamanho, melhor, limite, base = [], None, None, MENOR_CONTEXTO, {}
    s.parar_um('ollama', estado)
    antes = nvidia()   # a placa sem o nosso modelo

    def provar(nome, ajustes, contexto, sempre=False):
        nonlocal tamanho, limite
        if provas and not sempre and time.monotonic() - segunda > NAO_COMECAR:
            return None
        teste = {**c, 'otimizado': {modelo: {**marca, 'ajustes': ajustes, 'contexto': contexto}}}
        try:
            s.iniciar_um('ollama', teste, estado)
            m = medir(lambda corpo, prazo: s.gerar(teste, corpo, prazo), modelo, tamanho, POR_VEZ if provas else 300)   # a primeira vez ainda lê o modelo do disco
            tamanho = tamanho or m['tamanho']
            m.update(nome=nome, ajustes=ajustes, contexto=contexto, parte=s.carregado(c)[1])
            if len(provas) < 2:
                limite = min(MAIOR_CONTEXTO, s.limite_modelo(c))
        except (OSError, ValueError, KeyError, TypeError, http.client.HTTPException, s.Falha) as e:
            corpo = e.read().decode('utf-8', 'replace') if isinstance(e, urllib.error.HTTPError) else ''
            s.anotar(f'otimizar: {nome} {contexto} falhou: {type(e).__name__} {e} {corpo}'[:400])
            provas.append(f'{nome} failed')
            s.parar_um('ollama', estado)   # pode ter ficado travado
            return None
        provas.append(f'{nome} {contexto // 1024}k: {m["resposta"]:.1f}/{m["leitura"]:.0f}, {m["parte"]}%')
        s.anotar('otimizar: ' + provas[-1])
        return m

    def tentar(nome, ajustes, contexto=None, ganho=GANHO):
        nonlocal melhor
        m = provar(nome, {**base, **ajustes}, contexto or comum)
        if m and (melhor is None or nota(melhor) > nota(m) * ganho):
            melhor = m

    def na_placa():
        return melhor and melhor['parte'] >= 99

    def lento():
        return not na_placa() or melhor['resposta'] < RAPIDO

    auto = melhor = provar('auto', {}, comum)
    carga = round(auto['carga'], 1) if auto else None   # só a primeira leu o modelo do disco
    segunda = time.monotonic()   # a primeira prova pode ter gastado muito lendo do disco: o tempo das outras conta daqui
    vistas = s.placas()
    if not vistas and antes:
        # O driver mostra a placa e o motor não: às vezes ele só não esperou a placa acordar. Uma nova partida resolve.
        s.parar_um('ollama', estado)
        tentar('retry', {})
        vistas = s.placas()
    if s.adivinha(c):
        # O modelo adivinha as palavras seguintes e confere depois. Errando muito, perde tempo: o que vencer aqui vale para as outras provas.
        tentar('nodraft', {'rascunho': 0})
        base = melhor['ajustes'] if melhor else {}
    cuda = len(vistas) == 1 and vistas[0]['tipo'].upper() == 'CUDA'
    if cuda and antes and (lento() or megas(vistas[0]['livre']) - antes['memory.free'] > 500):
        tentar('fit', {'folga': 'medida'})
    if vistas and not na_placa() and comum > MENOR_CONTEXTO:
        tentar('fit', {'folga': 'medida'} if cuda and antes else {}, MENOR_CONTEXTO, 1.3)
    if vistas and lento():
        tentar('compute', {'folga': 'tudo'})
        tentar('cpu', {'modo': 'processador'})
    if cuda and (not melhor or melhor['resposta'] < RAPIDO):
        tentar('vulkan', {'modo': 'vulkan'})
    if not vistas and s.ignorou_integrada():
        tentar('igpu', {'modo': 'integrada'})
    if melhor and melhor['parte'] < 99:
        for n in dict.fromkeys(nucleos()):
            if n > 1:
                tentar('threads' + str(n), {**melhor['ajustes'], 'nucleos': n}, melhor['contexto'])
        if memoria()[1] > 6:
            tentar('f16', {**melhor['ajustes'], 'memoria': 'f16'}, melhor['contexto'])
    if not melhor or melhor['ajustes'] or melhor['contexto'] != comum:
        # Tira-teima: outro programa pode ter atrapalhado só a primeira medição. O modo normal perde apenas se perder duas vezes.
        if m := provar('again', {}, comum, True):
            auto = min(filter(None, (auto, m)), key=nota)
            if not melhor or nota(m) < nota(melhor) * GANHO:
                melhor = m
    if not melhor:
        raise s.Falha(t('otim.falhou'))
    if not lento() and melhor['placa']:
        # Sobrou placa: uma conversa mais longa sai de graça, enquanto couber inteira e a velocidade ficar igual.
        teto = nota(melhor) * GANHO
        while melhor['contexto'] * 2 <= limite:
            m = provar('context', melhor['ajustes'], melhor['contexto'] * 2)
            if not m or m['parte'] < 99 or nota(m) > teto or not m['placa'] or m['placa']['memory.free'] < SOBRA:
                break
            melhor = m
    return {**marca, 'ajustes': melhor['ajustes'], 'contexto': melhor['contexto'], 'parte': melhor['parte'],
            'viu': bool(vistas), 'resposta': round(melhor['resposta'], 1), 'leitura': round(melhor['leitura']),
            'carga': carga, **condicoes(melhor),
            'antes': round(auto['resposta'], 1) if auto else 0, 'avisos': avisos(s, melhor, vistas, antes, modelo),
            'provas': provas, 'levou': round(time.monotonic() - inicio), 'em': time.strftime('%Y-%m-%d %H:%M')}


def avisos(s, m, vistas, antes, modelo):
    """O que só a pessoa pode resolver. O texto é traduzido na hora de mostrar."""
    lista = []
    bateria, economia = energia()
    if bateria:
        lista.append({'texto': 'otim.aviso.bateria', 'valor': ''})
    elif economia:
        lista.append({'texto': 'otim.aviso.economia', 'valor': ''})
    if not vistas or vistas[0]['tipo'].upper() != 'CUDA':
        nomes = presentes()
        if n := next((x for x in nomes if 'NVIDIA' in x.upper()), None):
            lista.append({'texto': 'otim.aviso.driver', 'valor': f'{n}: https://www.nvidia.com/drivers'})
        elif not vistas and (n := next((x for x in nomes if re.search(r'Radeon.*(RX|Pro)\s?\w*\d', x)), None)):
            lista.append({'texto': 'otim.aviso.driver', 'valor': f'{n}: https://www.amd.com/support'})
    if m['placa'] and int(m['placa']['clocks_throttle_reasons.active'] or 0) & FREADA:
        lista.append({'texto': 'otim.aviso.calor', 'valor': ''})
    if antes and m['parte'] < 99 and antes['memory.free'] < antes['memory.total'] * .7:
        lista.append({'texto': 'otim.aviso.ocupada', 'valor': round((antes['memory.total'] - antes['memory.free']) / 1024, 1)})
    if memoria()[1] < 1.5:
        lista.append({'texto': 'otim.aviso.memoria', 'valor': ''})
    fichas = s.ler(s.APP / 'modelos.json', [])
    atual = next((f for f in fichas if f['id'] == modelo), None)
    if atual and m['resposta'] < 8:
        video = max([megas(p['total']) / 1024 for p in vistas] or [0])
        # Fora da placa, conta o que o modelo lê por vez, e não o tamanho: um menor pode ser mais lento.
        peso = lambda f: f.get('por_vez') or f['gb']
        # Só sugere do mesmo tipo: quem usa um original não recebe a sugestão de um abliterado, nem o contrário.
        cabem = [f for f in fichas if bool(f.get('original')) == bool(atual.get('original')) and f['gb'] < atual['gb'] / 1.3 and (f['gb'] + 1 <= video or peso(f) < peso(atual) * (.7 if f.get('por_vez') else .5))]
        if cabem:
            lista.append({'texto': 'otim.aviso.menor', 'valor': max(cabem, key=lambda f: f['gb'])['nome']})
    if not lista and m['parte'] >= 99 and m['resposta'] < 8:
        lista.append({'texto': 'otim.aviso.lenta', 'valor': ''})   # cabe inteiro na placa, e mesmo assim se arrasta
    return lista


# ---- O que mostrar

def numero(x):
    if isinstance(x, str):
        return x
    x = f'{x:.0f}' if x >= 10 else f'{x:.1f}'
    return x if idioma() == 'en' else x.replace('.', ',')


def onde(parte, modo, viu):
    if parte >= 99:
        return t('otim.onde.placa')
    if parte >= 3:
        return t('otim.onde.parte', parte)
    return t('otim.onde.contas' if viu and modo != 'processador' else 'otim.onde.processador')


def frase(c):
    """O resultado em palavras simples, uma informação por linha. Vazio se este modelo nunca foi otimizado neste computador."""
    o = feito(c)
    if not o:
        return ''
    linhas = [t('otim.velocidade', numero(o['resposta']), onde(o['parte'], o['ajustes'].get('modo'), o['viu']))]
    if o['antes'] and o['resposta'] > o['antes'] * GANHO:
        linhas.append(t('otim.antes', numero(o['antes'])))
    if o['contexto'] > o['comum']:
        linhas.append(t('otim.contexto', round(o['contexto'] / o['comum'])))
    return '\n'.join(linhas + [t(a['texto'], numero(a['valor'])) for a in o['avisos']])
