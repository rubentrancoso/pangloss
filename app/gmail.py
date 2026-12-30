"""Acesso ao Gmail para o Open WebUI: servidor MCP local, só com a biblioteca padrão do Python.

Ferramentas: search e read (caixa aberta em modo somente leitura), create_draft e send.
Todo e-mail passa pelos rascunhos: send só aceita o id de um rascunho e depois o manda para a lixeira. Nada mais é apagado ou movido.
A senha de app do Google é digitada pelo usuário na janela de --configurar e fica cifrada pelo Windows (DPAPI),
legível apenas pela conta do Windows que a gravou. Mensagens e senha não vão para log.
Uso: gmail.py <porta> <arquivo da credencial>  |  gmail.py --configurar <arquivo da credencial>
"""
import contextlib,ctypes,email,email.policy,email.utils,html,imaplib,json,os,pathlib,re,smtplib,ssl,sys
from ctypes import wintypes
from email.message import EmailMessage
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
from textos import t  # noqa: E402
LIMITE_PEDIDO=1024*1024
LIMITE_TEXTO=6000   # o modelo local tem contexto curto
ESPERA=30
CREDENCIAL=None
PORTA=None

class Falha(Exception):"""Erro com mensagem própria para o modelo e o usuário."""

class Blob(ctypes.Structure):_fields_=[('n',wintypes.DWORD),('p',ctypes.POINTER(ctypes.c_char))]

def dpapi(funcao,dados):
 entrada=Blob(len(dados),ctypes.cast(ctypes.create_string_buffer(dados,len(dados)),ctypes.POINTER(ctypes.c_char)));saida=Blob()
 if not getattr(ctypes.windll.crypt32,funcao)(ctypes.byref(entrada),None,None,None,None,1,ctypes.byref(saida)):raise Falha(t('gmail.credencial'))
 try:return ctypes.string_at(saida.p,saida.n)
 finally:
  ctypes.windll.kernel32.LocalFree.argtypes=[ctypes.c_void_p];ctypes.windll.kernel32.LocalFree(saida.p)

def gravar(caminho,conta,senha):
 tmp=caminho.with_suffix('.tmp');tmp.write_bytes(dpapi('CryptProtectData',json.dumps([conta,senha]).encode()));os.replace(tmp,caminho)

def credencial():
 try:dados=CREDENCIAL.read_bytes()
 except FileNotFoundError:raise Falha(t('gmail.sem_config'))
 return json.loads(dpapi('CryptUnprotectData',dados))

@contextlib.contextmanager
def caixa(conta=None,senha=None):
 if conta is None:conta,senha=credencial()
 m=imaplib.IMAP4_SSL('imap.gmail.com',ssl_context=ssl.create_default_context(),timeout=ESPERA)
 try:
  try:m.login(conta,senha)
  except imaplib.IMAP4.error:raise Falha(t('gmail.login'))
  yield m
 finally:
  with contextlib.suppress(Exception):m.logout()

def pasta(m,marca):
 # O nome da pasta muda com o idioma da conta; a marca (\All, \Drafts) não.
 for linha in m.list()[1]:
  achado=re.match(rb'\((.*?)\) "[^"]*" (.+)$',linha or b'')
  if achado and marca.encode() in achado[1].split():return achado[2].decode()
 raise Falha(t('gmail.pasta',marca))

def abrir_tudo(m):
 if m.select(pasta(m,'\\All'),readonly=True)[0]!='OK':raise Falha(t('gmail.caixa'))

def mensagem(m,ident,partes):
 if not re.fullmatch(r'[0-9]{1,12}',str(ident)):raise Falha(t('gmail.id_invalido'))
 ok,dados=m.uid('FETCH',str(ident),partes)
 bruto=next((d for d in dados or [] if isinstance(d,tuple)),None)
 if ok!='OK' or bruto is None:raise Falha(t('gmail.sem_mensagem',ident))
 return bruto[0],email.message_from_bytes(bruto[1],policy=email.policy.default)

def cabecalho(msg,nome):
 try:return ' '.join(str(msg[nome] or '').split())
 except Exception:return t('gmail.ilegivel')

def search(query='in:inbox',limit=10):
 limite=max(1,min(int(limit),25))
 with caixa() as m:
  abrir_tudo(m);m.literal=str(query).encode('utf-8')
  ok,dados=m.uid('SEARCH','CHARSET','UTF-8','X-GM-RAW')
  if ok!='OK':raise Falha(t('gmail.busca_recusada'))
  ids=dados[0].split();linhas=[]
  for i in reversed(ids[-limite:]):
   marcas,msg=mensagem(m,i.decode(),'(FLAGS BODY.PEEK[HEADER.FIELDS (FROM TO SUBJECT DATE)])')
   linhas.append({'id':i.decode(),'from':cabecalho(msg,'From'),'to':cabecalho(msg,'To')[:200],'subject':cabecalho(msg,'Subject'),'date':cabecalho(msg,'Date'),'read':b'\\Seen' in marcas})
 return json.dumps({'total_found':len(ids),'messages':linhas},ensure_ascii=False)

def texto_de(msg):
 parte=msg.get_body(('plain','html'))
 if parte is None:return ''
 try:texto=parte.get_content()
 except (LookupError,KeyError):texto=(parte.get_payload(decode=True) or b'').decode('utf-8','replace')
 if parte.get_content_type()=='text/html':
  texto=re.sub(r'(?is)<(script|style|head)\b.*?</\1\s*>','',texto);texto=re.sub(r'(?i)<br\s*/?>|</(p|div|tr|li|h[1-6])>','\n',texto);texto=html.unescape(re.sub(r'<[^>]+>','',texto))
 return re.sub(r'\n\s*\n+','\n\n',re.sub(r'[ \t\r\u200b\u200c\u00ad\u034f]+',' ',texto)).strip()

def read(id):
 with caixa() as m:
  abrir_tudo(m);_,msg=mensagem(m,id,'(BODY.PEEK[])')
 texto=texto_de(msg);anexos=[a.get_filename() or a.get_content_type() for a in msg.iter_attachments()]
 return json.dumps({'id':str(id),'from':cabecalho(msg,'From'),'to':cabecalho(msg,'To'),'cc':cabecalho(msg,'Cc'),'subject':cabecalho(msg,'Subject'),'date':cabecalho(msg,'Date'),'attachments':anexos,'text':texto[:LIMITE_TEXTO],'truncated':len(texto)>LIMITE_TEXTO},ensure_ascii=False)

def montar(m,conta,para,assunto,texto,responder_a):
 enderecos=[e for _,e in email.utils.getaddresses([str(para)])]
 if not enderecos or any(not re.fullmatch(r'[^\s@<>,;]+@[^\s@<>,;]+\.[^\s@<>,;]+',e) for e in enderecos):raise Falha(t('gmail.destinatario'))
 if any(c in str(assunto) for c in '\r\n'):raise Falha(t('gmail.assunto'))
 msg=EmailMessage();msg['From']=conta;msg['To']=', '.join(enderecos);msg['Subject']=str(assunto);msg['Date']=email.utils.localtime();msg['Message-ID']=email.utils.make_msgid(domain='gmail.com');msg.set_content(str(texto))
 if responder_a:
  abrir_tudo(m);_,origem=mensagem(m,responder_a,'(BODY.PEEK[HEADER.FIELDS (MESSAGE-ID REFERENCES)])');alvo=cabecalho(origem,'Message-ID')
  if alvo:msg['In-Reply-To']=alvo;msg['References']=(cabecalho(origem,'References')+' '+alvo).strip()
 return msg,enderecos

def create_draft(to,subject,text,reply_to=None):
 conta,senha=credencial()
 with caixa(conta,senha) as m:
  msg,destinos=montar(m,conta,to,subject,text,reply_to);rascunhos=pasta(m,'\\Drafts')
  ok,dados=m.append(rascunhos,'(\\Draft)',None,msg.as_bytes(policy=email.policy.SMTP))
  if ok!='OK':raise Falha(t('gmail.sem_rascunho'))
  # O rascunho já existe: falha daqui em diante não pode parecer erro, ou o modelo criaria outro.
  with contextlib.suppress(Exception):
   uid=re.search(rb'APPENDUID \d+ (\d+)',dados[0])[1].decode();m.select(rascunhos,readonly=True)
   fixo=re.search(rb'X-GM-MSGID (\d+)',m.uid('FETCH',uid,'(X-GM-MSGID)')[1][0])[1].decode()
   abrir_tudo(m);ident=m.uid('SEARCH','X-GM-MSGID',fixo)[1][0].split()[0].decode()
   return t('gmail.rascunho_id',', '.join(destinos),ident)
 return t('gmail.rascunho_sem_id',', '.join(destinos))

def send(id):
 """Envia um rascunho que já está no Gmail, como ele estiver lá, e o tira dos rascunhos."""
 conta,senha=credencial()
 with caixa(conta,senha) as m:
  abrir_tudo(m);marcas,msg=mensagem(m,id,'(X-GM-LABELS BODY.PEEK[])')
  # Em Todos os e-mails o Gmail indica o rascunho pela etiqueta "\\Draft"; a marca comum (FLAGS) vem vazia.
  if b'"\\\\Draft"' not in marcas:raise Falha(t('gmail.nao_e_rascunho'))
  destinos=[e for _,e in email.utils.getaddresses([str(v) for c in ('To','Cc','Bcc') for v in msg.get_all(c,[])]) if e]
  if not destinos:raise Falha(t('gmail.sem_destinatario'))
  for nome,valor in (('Date',email.utils.localtime()),('Message-ID',email.utils.make_msgid(domain='gmail.com'))):del msg[nome];msg[nome]=valor
  s=smtplib.SMTP_SSL('smtp.gmail.com',465,context=ssl.create_default_context(),timeout=ESPERA)
  try:
   try:s.login(conta,senha)
   except smtplib.SMTPAuthenticationError:raise Falha(t('gmail.login_envio'))
   try:recusados=s.send_message(msg,from_addr=conta,to_addrs=destinos)
   except (smtplib.SMTPResponseException,smtplib.SMTPRecipientsRefused):raise Falha(t('gmail.recusou'))
   except (smtplib.SMTPException,OSError):raise Falha(t('gmail.caiu'))
  finally:
   # Erro ao desligar, com o e-mail já aceito, não pode parecer falha de envio.
   with contextlib.suppress(Exception):s.quit()
  # Tirar dos rascunhos impede que o mesmo e-mail saia duas vezes. Fica 30 dias na lixeira do Gmail.
  try:tirado=m.select(pasta(m,'\\All'))[0]=='OK' and m.uid('STORE',str(id),'+X-GM-LABELS','(\\Trash)')[0]=='OK'
  except Exception:tirado=False
 fim='' if tirado else t('gmail.continua')
 if recusados:return t('gmail.em_parte',', '.join(recusados))+fim
 return t('gmail.enviado',', '.join(destinos),cabecalho(msg,'Subject'))+fim

T={'type':'string'}
def descrito(chave,**mais):return {**T,**mais,'description':t('gmail.'+chave)}
ESCREVER={'type':'object','properties':{'to':descrito('p_to'),'subject':T,'text':descrito('p_text'),'reply_to':descrito('p_reply_to')},'required':['to','subject','text']}
# Nomes em inglês nas três línguas: o modelo e as autorizações dependem deles. As descrições mudam com a língua.
FERRAMENTAS={
 'search':(search,t('gmail.d_search'),{'type':'object','properties':{'query':descrito('p_query'),'limit':descrito('p_limit',type='integer')},'required':['query']},True),
 'read':(read,t('gmail.d_read'),{'type':'object','properties':{'id':T},'required':['id']},True),
 'create_draft':(create_draft,t('gmail.d_create_draft'),ESCREVER,False),
 'send':(send,t('gmail.d_send'),{'type':'object','properties':{'id':descrito('p_id_rascunho')},'required':['id']},False),
}

def executar(nome,argumentos):
 try:
  if nome not in FERRAMENTAS:raise Falha(t('gmail.ferramenta'))
  funcao,_,esquema,_=FERRAMENTAS[nome];argumentos=argumentos or {}
  if set(argumentos)-set(esquema['properties']) or set(esquema['required'])-set(argumentos):raise Falha(t('gmail.parametros',', '.join(esquema['properties'])))
  return funcao(**argumentos),False
 except Falha as e:return str(e),True
 # O texto do erro pode conter dados da conta: só o tipo sai daqui.
 except Exception as e:return t('gmail.falha',type(e).__name__),True

def atender(pedido):
 metodo=pedido.get('method');p=pedido.get('params') or {}
 if metodo=='initialize':return {'protocolVersion':'2025-06-18','capabilities':{'tools':{}},'serverInfo':{'name':'gmail-local','version':'1'}}
 if metodo=='ping':return {}
 if metodo=='tools/list':return {'tools':[{'name':n,'description':d,'inputSchema':e,'annotations':{'readOnlyHint':l}} for n,(_,d,e,l) in FERRAMENTAS.items()]}
 if metodo=='tools/call':
  texto,erro=executar(p.get('name'),p.get('arguments'));return {'content':[{'type':'text','text':texto}],'isError':erro}
 return None

class Rota(BaseHTTPRequestHandler):
 timeout=60
 def responder(self,codigo,corpo=None):
  dados=b'' if corpo is None else json.dumps(corpo).encode();self.send_response(codigo)
  if dados:self.send_header('Content-Type','application/json')
  self.send_header('Content-Length',str(len(dados)));self.end_headers();self.wfile.write(dados)
 def local(self):
  # Uma página aberta no navegador manda Origin ou outro Host; o Open WebUI não.
  return self.headers.get('Host') in (f'127.0.0.1:{PORTA}',f'localhost:{PORTA}') and self.headers.get('Origin') is None
 def do_GET(self):self.responder(200 if self.path=='/health' else 405,{'status':True} if self.path=='/health' else None)
 def do_DELETE(self):self.responder(405)
 def do_POST(self):
  if self.path!='/mcp':return self.responder(404)
  if not self.local():return self.responder(403)
  try:
   tamanho=int(self.headers.get('Content-Length',0))
   if not 0<tamanho<=LIMITE_PEDIDO:return self.responder(413)
   pedido=json.loads(self.rfile.read(tamanho))
   if not isinstance(pedido,dict):return self.responder(400)
  except ValueError:return self.responder(400)
  if 'id' not in pedido:return self.responder(202)
  resultado=atender(pedido);base={'jsonrpc':'2.0','id':pedido['id']}
  self.responder(200,{**base,'result':resultado} if resultado is not None else {**base,'error':{'code':-32601,'message':'Method not found'}})
 def log_message(self,*_):pass

def configurar(caminho):
 import tkinter as tk
 from tkinter import messagebox
 ctypes.windll.shell32.SetCurrentProcessExplicitAppUserModelID('Pangloss')  # na barra de tarefas, é o Pangloss e não o Python
 j=tk.Tk();j.title(t('gmail.janela'));j.attributes('-topmost',True);j.resizable(False,False)
 with contextlib.suppress(tk.TclError):j.iconbitmap(default=str(pathlib.Path(__file__).with_name('icone.ico')))
 tk.Label(j,text=t('gmail.ligar'),font=('Segoe UI',14,'bold')).pack(padx=24,pady=(18,6))
 tk.Label(j,text=t('gmail.explica'),font=('Segoe UI',10)).pack(padx=24)
 campos=[]
 for rotulo,oculto in ((t('gmail.seu_email'),''),(t('gmail.senha_app'),'•')):
  tk.Label(j,text=rotulo,font=('Segoe UI',10)).pack(anchor='w',padx=24,pady=(12,0));c=tk.Entry(j,width=44,show=oculto,font=('Segoe UI',11));c.pack(padx=24);campos.append(c)
 def salvar():
  conta=campos[0].get().strip();senha=''.join(campos[1].get().split())
  if '@' not in conta or not re.fullmatch('[A-Za-z]{16}',senha):return messagebox.showerror('Gmail',t('gmail.confira'),parent=j)
  try:
   with caixa(conta,senha):pass
   gravar(caminho,conta,senha)
  except Falha as e:return messagebox.showerror('Gmail',str(e),parent=j)
  except Exception:return messagebox.showerror('Gmail',t('gmail.sem_google'),parent=j)
  messagebox.showinfo('Gmail',t('gmail.pronto'),parent=j);j.destroy()
 tk.Button(j,text=t('gmail.testar'),command=salvar,font=('Segoe UI',11)).pack(pady=18);campos[0].focus_force();j.mainloop()

if __name__=='__main__':
 if sys.argv[1]=='--configurar':configurar(pathlib.Path(sys.argv[2]))
 else:
  PORTA=int(sys.argv[1]);CREDENCIAL=pathlib.Path(sys.argv[2]);ThreadingHTTPServer(('127.0.0.1',PORTA),Rota).serve_forever()
