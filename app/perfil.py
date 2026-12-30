"""Monta o assistente (instruções e ferramentas) só com as funções que o usuário ligou."""
from textos import t

WINDOWS_ARQUIVOS = ['FileSystem']
WINDOWS_TERMINAL = ['PowerShell', 'App', 'Snapshot', 'Screenshot', 'Click', 'Type', 'Scroll', 'Shortcut', 'Wait']
NAVEGADOR = ['browser_' + n for n in ('navigate', 'navigate_back', 'snapshot', 'find', 'click', 'type',
                                      'press_key', 'select_option', 'tabs', 'wait_for')]
GMAIL = ['search', 'read', 'create_draft', 'send']
# Tudo o que não é a hora certa fica fora: menos ferramentas, menos confusão para modelos pequenos.
EMBUTIDAS = ('notes', 'user_input', 'files', 'knowledge', 'chats', 'users', 'subagents', 'memory', 'image_generation',
             'video_generation', 'code_interpreter', 'canvas', 'artifacts', 'channels', 'skills', 'tools', 'models',
             'todos', 'automations', 'tasks', 'calendar', 'notifications', 'visualizations')


def ferramentas_windows(funcoes):
    lista = []
    if funcoes.get('arquivos') or funcoes.get('drive'):
        lista += WINDOWS_ARQUIVOS
    if funcoes.get('terminal'):
        lista += WINDOWS_TERMINAL
    return lista


# Função, id da conexão, serviço que atende e ferramentas permitidas. O id vira o começo do nome da ferramenta.
# Cada função tem a sua linha no menu Ferramentas da conversa, com o mesmo nome do painel, mesmo quando
# duas usam o mesmo serviço. A busca não está aqui: ela é do próprio Open WebUI e tem botão separado.
CONEXOES = (('arquivos', 'arquivos', 'windows', WINDOWS_ARQUIVOS), ('drive', 'drive', 'windows', WINDOWS_ARQUIVOS),
            ('terminal', 'terminal', 'windows', WINDOWS_TERMINAL), ('navegador', 'browser', 'navegador', NAVEGADOR),
            ('gmail', 'gmail', 'gmail', GMAIL))


def servidores(funcoes):
    return [c for c in CONEXOES if funcoes.get(c[0])]


def conexoes(funcoes, portas):
    return [{
        'url': f'http://127.0.0.1:{portas[porta]}/mcp', 'path': 'openapi.json', 'type': 'mcp', 'auth_type': 'none',
        'forward_cookies': False, 'headers': None, 'key': '',
        'config': {'enable': True, 'function_name_filter_list': ','.join(lista), 'access_grants': []},
        'info': {'id': ident, 'name': t('funcao.' + funcao), 'description': t('funcao.' + funcao + '.sobre')}, 'spec_type': 'url', 'spec': '',
    } for funcao, ident, porta, lista in servidores(funcoes)]


def instrucoes(funcoes, pasta_trabalho, pasta_drive):
    f = funcoes
    if not any(f.values()):
        return t('modelo.so_conversa')
    b = [t('modelo.agente')]
    if f.get('arquivos'):
        b.append(t('modelo.arquivos'))
    if f.get('drive') and pasta_drive:
        b.append(t('modelo.drive', pasta_drive))
    b += [t('modelo.' + n) for n in ('terminal', 'busca', 'navegador', 'gmail') if f.get(n)]
    if f.get('arquivos') or f.get('terminal'):
        b.append(t('modelo.pasta', pasta_trabalho))
    return '\n'.join(b + [t('modelo.como')])


def modos(raciocinio):
    """Os modos da lista da conversa, a partir do que o Ollama diz que o modelo aceita: [(nome, valor, é o padrão)].

    Quem só liga e desliga o raciocínio ganha Rápido e Pensado. Quem tem níveis ganha também o Normal, que é o padrão dele.
    """
    valores = (raciocinio or {}).get('values') or []
    niveis = [v for v in valores if v not in (False, 'off')]
    if len(valores) < 2 or not niveis:
        return []
    padrao = raciocinio.get('default')
    rapido = False if False in valores else 'off' if 'off' in valores else niveis[0]
    lista = [('rapido', rapido), ('pensado', niveis[-1])]
    if rapido == niveis[-1]:
        return []
    if padrao in niveis[:-1] and padrao != rapido:
        lista.insert(1, ('normal', padrao))
    return [(nome, valor, valor == padrao) for nome, valor in lista]


def perfil(cfg):
    f = cfg['funcoes']
    params = {'system': instrucoes(f, cfg['pasta_trabalho'], cfg.get('pasta_drive', '')),
              'function_calling': 'native', 'tool_approval_mode': 'auto'}
    ligadas = [n for n in ('busca', 'navegador', 'arquivos', 'terminal', 'gmail', 'drive') if f.get(n)]
    meta = {'description': t('modelo.ligadas', ', '.join(t('funcao.' + n) for n in ligadas)) if ligadas else t('modelo.nenhuma'),
            'capabilities': {'vision': True, 'file_upload': True, 'web_search': bool(f.get('busca')), 'image_generation': False,
                             'video_generation': False, 'code_interpreter': False, 'terminal': False, 'citations': True,
                             'status_updates': True, 'memory': False, 'builtin_tools': bool(ligadas)},
            'builtinTools': {'time': True, **{n: False for n in EMBUTIDAS}},
            'toolIds': ['server:mcp:' + s[1] for s in servidores(f)],
            'defaultFeatureIds': ['web_search'] if f.get('busca') else []}
    return params, meta
