"""Decide quais ferramentas do Open WebUI dispensam o Allow. Regra fixa, sem modelo e sem internet.

Responde ao formato "Decisions API" do modo automático de autorização (chat.tool_permissions.auto).
Passam direto: a busca na web embutida, a data e hora, a navegação e, no Gmail, buscar, ler e criar rascunho.
Enviar e-mail e tudo o que mexe no computador (terminal, arquivos, programas) pede Allow na primeira vez
em cada conversa; esse Allow vale para a mesma ferramenta até o fim da conversa.
Pedido que não se entenda, ou conversa que não se identifique com certeza, exige Allow.
Se este serviço estiver desligado, o próprio Open WebUI volta a pedir Allow para tudo.
Nada do que chega aqui é gravado: o pedido inclui mensagens da conversa.
"""
import contextlib,json,pathlib,sqlite3,sys
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
EMBUTIDAS={'search_web','fetch_url','get_current_timestamp'}
# Lista fechada: enviar arquivos do PC e executar código pelo navegador ficam de fora e pediriam Allow.
NAVEGADOR={'browser_browser_'+n for n in ('navigate','navigate_back','snapshot','find','click','type','press_key','select_option','tabs','wait_for')}
GMAIL={'gmail_search','gmail_read','gmail_create_draft'}
LIMITE=1024*1024
BANCO=None

def conversas_abertas(banco,texto):
 # O pedido não traz o número da conversa: ela é a que tem resposta em andamento para esta mesma mensagem.
 abertas=banco.execute("select distinct r.chat_id,p.content from chat_message r join chat_message p on p.chat_id=r.chat_id and p.role='user' and (p.id=r.parent_id or p.id=r.chat_id||'-'||r.parent_id) where r.role='assistant' and r.done=0").fetchall()
 return {chat for chat,conteudo in abertas if json.loads(conteudo or 'null')==texto}

def liberada_na_conversa(pedido):
 """O usuário já clicou em Allow para esta ferramenta nesta conversa? Consulta o histórico do Open WebUI, só leitura."""
 if BANCO is None:return False
 texto=pedido['user_request'];nome=pedido['tool']['name'];tipo=pedido['execution_context']['tool_type']
 if not isinstance(texto,str) or not texto.strip():return False
 with contextlib.closing(sqlite3.connect(BANCO,uri=True,timeout=2)) as banco:
  conversas=conversas_abertas(banco,texto)
  if len(conversas)!=1:return False
  for (saida,) in banco.execute("select output from chat_message where chat_id=? and role='assistant' and output is not null",tuple(conversas)):
   for item in json.loads(saida) or []:
    if item.get('type')=='function_call' and item.get('name')==nome and item.get('tool_type')==tipo and item.get('approved') is True:return True
 return False

def exige_allow(entrada):
 try:
  pedido=json.loads(entrada);contexto=pedido['execution_context']
  if contexto['machine_id'] is not None:return True
  nome=pedido['tool']['name']
  if contexto['tool_type']=='mcp' and nome in NAVEGADOR|GMAIL:return False
  # Só ferramentas embutidas: uma ferramenta externa com o mesmo nome não herda a liberação.
  if contexto['tool_type']=='builtin' and nome in EMBUTIDAS:return False
  return not liberada_na_conversa(pedido)
 except (AttributeError,KeyError,TypeError,ValueError,sqlite3.Error):return True

class Rota(BaseHTTPRequestHandler):
 timeout=10
 def responder(self,codigo,corpo):
  dados=json.dumps(corpo).encode();self.send_response(codigo);self.send_header('Content-Type','application/json')
  self.send_header('Content-Length',str(len(dados)));self.end_headers();self.wfile.write(dados)
 def do_GET(self):self.responder(200 if self.path=='/health' else 404,{'status':self.path=='/health'})
 def do_POST(self):
  if self.path!='/decisions':return self.responder(404,{})
  try:
   tamanho=int(self.headers.get('Content-Length',0))
   if not 0<tamanho<=LIMITE:return self.responder(413,{})
   pedido=json.loads(self.rfile.read(tamanho));nomes=[p['name'] for p in pedido['questions']]
   # Responde apenas à pergunta de autorização; a busca de ferramentas usa o mesmo formato para outro fim.
   if nomes!=['requires_confirmation']:return self.responder(400,{})
   valor=1.0 if exige_allow(pedido['input']) else 0.0
  except (KeyError,TypeError,ValueError):return self.responder(400,{})
  self.responder(200,{'answers':[{'type':'predicate','name':'requires_confirmation','probability':valor}]})
 def log_message(self,*_):pass

if __name__=='__main__':
 if len(sys.argv)>2:BANCO=pathlib.Path(sys.argv[2]).as_uri()+'?mode=ro'
 ThreadingHTTPServer(('127.0.0.1',int(sys.argv[1])),Rota).serve_forever()
