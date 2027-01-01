"""Reconhecimento de voz experimental e opcional: recebe a gravação do Open WebUI e devolve o texto, tudo neste computador.

Fala o formato de transcrição da OpenAI, que o Open WebUI já conhece. Aqui o som gravado vira mono de 16 kHz (PyAV, que
vem com o Open WebUI); quem entende a fala é o TinyASR oficial, no voz.cjs. Nenhum som nem texto é gravado em disco.
Uso: voz.py <porta> <node.exe> <voz.cjs> <opções em JSON>
"""
import email.parser
import email.policy
import io
import json
import struct
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import av

LIMITE = 200 * 1024 * 1024
DEMORA = 280   # segundos; o Open WebUI desiste da transcrição depois de cinco minutos
um_por_vez = threading.Lock()
motor = None


def ligar():
    global motor
    motor = subprocess.Popen(sys.argv[2:5], stdin=subprocess.PIPE, stdout=subprocess.PIPE, creationflags=0x08000000)
    if not json.loads(motor.stdout.readline() or '{}').get('pronto'):
        raise RuntimeError('TinyASR')


def abrir_som(dados):
    saida, conversor = bytearray(), av.AudioResampler('flt', 'mono', 16000)
    with av.open(io.BytesIO(dados)) as gravacao:
        for quadro in gravacao.decode(audio=0):
            for q in conversor.resample(quadro):
                saida += bytes(q.planes[0])[:q.samples * 4]
        for q in conversor.resample(None):
            saida += bytes(q.planes[0])[:q.samples * 4]
    return bytes(saida)


def escrever(som):
    with um_por_vez:
        if motor.poll() is not None:
            ligar()
        # Se a conta travar, o motor é fechado e a próxima gravação abre outro.
        relogio = threading.Timer(DEMORA, motor.kill)
        relogio.start()
        try:
            motor.stdin.write(struct.pack('<I', len(som)) + som)
            motor.stdin.flush()
            resposta = json.loads(motor.stdout.readline() or '{"erro": "TinyASR"}')
        finally:
            relogio.cancel()
    if 'erro' in resposta:
        raise RuntimeError(resposta['erro'])
    return resposta['texto']


def arquivo_enviado(tipo, corpo):
    m = email.parser.BytesParser(policy=email.policy.HTTP).parsebytes(b'Content-Type: ' + tipo.encode('latin-1') + b'\r\n\r\n' + corpo)
    for parte in m.iter_parts():
        if parte.get_param('name', header='content-disposition') == 'file':
            return parte.get_payload(decode=True)
    raise ValueError('file')


class Rota(BaseHTTPRequestHandler):
    timeout = 60

    def responder(self, codigo, corpo):
        dados = json.dumps(corpo).encode()
        self.send_response(codigo)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(dados)))
        self.end_headers()
        self.wfile.write(dados)

    def do_GET(self):
        self.responder(200 if self.path == '/health' else 404, {'status': self.path == '/health'})

    def receber(self):
        """O que foi mandado, ou nada se passar do limite. O Open WebUI manda em pedaços, sem dizer antes o tamanho total."""
        if self.headers.get('Transfer-Encoding', '').lower() != 'chunked':
            tamanho = int(self.headers.get('Content-Length') or 0)
            return self.rfile.read(tamanho) if 0 < tamanho <= LIMITE else b''
        partes, total = [], 0
        while tamanho := int(self.rfile.readline(100).split(b';')[0], 16):
            total += tamanho
            if not 0 < tamanho <= total <= LIMITE:
                return b''
            partes.append(self.rfile.read(tamanho))
            self.rfile.readline(100)
        return b''.join(partes)

    def do_POST(self):
        # Uma página da internet não consegue mandar este cabeçalho para cá: só o Open WebUI usa o serviço.
        if self.path != '/v1/audio/transcriptions' or self.headers.get('Authorization') != 'Bearer local':
            return self.responder(404, {})
        corpo = self.receber()
        if not corpo:
            return self.responder(413, {'error': {'message': 'size'}})
        try:
            texto = escrever(abrir_som(arquivo_enviado(self.headers.get('Content-Type', ''), corpo)))
        except Exception as e:
            print(type(e).__name__, flush=True)   # só o tipo do erro: nada do que foi dito
            return self.responder(500, {'error': {'message': f'TinyASR: {type(e).__name__}'}})
        self.responder(200, {'text': texto})

    def log_message(self, *_):
        pass


if __name__ == '__main__':
    ligar()
    ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), Rota).serve_forever()
