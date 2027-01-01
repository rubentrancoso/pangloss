# A chave "Pesquisa aprofundada" do menu + da conversa. Não roda sozinho: o servicos.py grava este texto no cadastro
# de funções do Open WebUI, que o executa a cada mensagem enviada com a chave ligada.
INSTRUCOES = ''   # o servicos.py preenche, no idioma da instalação
NOME = ''


class Filter:
    def __init__(self):
        self.toggle = True   # é isto que faz a chave aparecer no menu, desligada
        self.icon = 'data:image/svg+xml,' + (
            "%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='currentColor' stroke-width='1.8' "
            "stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M4 5h10M4 10h6M4 15h5'/%3E%3Ccircle cx='15' cy='14' r='4.5'/%3E"
            "%3Cpath d='m18.3 17.3 3 3'/%3E%3C/svg%3E")

    async def inlet(self, body, __event_emitter__=None):
        if __event_emitter__:   # a linha acima da resposta, que fica guardada na conversa
            await __event_emitter__({'type': 'status', 'data': {'description': NOME, 'done': True}})
        # Pesquisar exige a busca: liga junto, mesmo que a outra chave esteja desligada.
        body['features'] = {**(body.get('features') or {}), 'web_search': True}
        mensagens = body.setdefault('messages', [])
        if mensagens and mensagens[0].get('role') == 'system' and isinstance(mensagens[0].get('content'), str):
            mensagens[0] = {**mensagens[0], 'content': mensagens[0]['content'] + '\n\n' + INSTRUCOES}
        else:
            mensagens.insert(0, {'role': 'system', 'content': INSTRUCOES})
        return body
