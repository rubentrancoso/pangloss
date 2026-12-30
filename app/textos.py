"""Textos em português, inglês e alemão, os mesmos do instalador (textos.json)."""
import ctypes, functools, json
from pathlib import Path

APP = Path(__file__).resolve().parent
LINGUAS = {'pt': 'pt-BR', 'en': 'en-US', 'de': 'de-DE'}
TEXTOS = json.loads((APP / 'textos.json').read_text(encoding='utf-8-sig'))


@functools.lru_cache(None)
def idioma():
    """A língua escolhida na instalação; sem ela, a do Windows."""
    try:
        escolhida = json.loads((APP.parent / 'dados' / 'config.json').read_text(encoding='utf-8-sig')).get('idioma')
    except (OSError, ValueError):
        escolhida = None
    if escolhida in LINGUAS:
        return escolhida
    return {0x16: 'pt', 0x07: 'de'}.get(ctypes.windll.kernel32.GetUserDefaultUILanguage() & 0x3FF, 'en')


def t(chave, *valores):
    texto = TEXTOS[chave][idioma()]
    return texto.format(*valores) if valores else texto
