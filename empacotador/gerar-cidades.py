"""Gera app/cidades.txt a partir de https://download.geonames.org/export/dump/cities15000.zip (GeoNames, CC BY 4.0).

Uso: python gerar-cidades.py cities15000.zip
Cada linha: país, nome, latitude, longitude, raio aproximado em km e, nas cidades maiores, os outros nomes dela ("München" para "Munich").
"""
import math
import re
import sys
import unicodedata
import zipfile
from pathlib import Path

BAIRROS = {'PPLX', 'PPLH', 'PPLQ', 'PPLW', 'PPLCH'}   # partes de uma cidade, abandonadas ou históricas
LATINO = re.compile(r"[A-Za-z\u00c0-\u024f\u1e00-\u1eff .'()/-]{4,40}")


def simples(x):
    return ''.join(l for l in unicodedata.normalize('NFD', x) if not unicodedata.combining(l)).casefold()


linhas = []
for x in zipfile.ZipFile(sys.argv[1]).read('cities15000.txt').decode('utf-8').splitlines():
    l = x.split('\t')
    if l[7] in BAIRROS:
        continue
    nome, gente = l[1], int(l[14] or 0)
    outros = {}
    if gente >= 100_000:
        for o in l[3].split(','):
            if LATINO.fullmatch(o) and not o.isupper() and simples(o) != simples(nome):
                outros.setdefault(simples(o), o)
    raio = math.sqrt(max(gente, 15_000) / 4000 / math.pi)
    linhas.append((l[8], nome, f'{float(l[4]):.3f}', f'{float(l[5]):.3f}', f'{raio:.1f}', '|'.join(sorted(outros.values()))))
linhas.sort(key=lambda l: (l[0], simples(l[1]), l[1]))
destino = Path(__file__).resolve().parent.parent / 'app' / 'cidades.txt'
texto = '# GeoNames, https://www.geonames.org, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Reduced by empacotador/gerar-cidades.py\n'
destino.write_text(texto + ''.join('\t'.join(l) + '\n' for l in linhas), 'utf-8', newline='\n')
print(len(linhas), 'cidades,', destino.stat().st_size // 1024, 'KB')
