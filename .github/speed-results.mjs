// Monta SPEED-RESULTS.md com as respostas do formulário. Uso: node speed-results.mjs respostas.csv
// Qualquer pessoa pode escrever qualquer coisa no formulário: só entra na tabela o que tem a forma do que o Pangloss manda.
import { readFileSync, writeFileSync } from 'node:fs'

const raiz = new URL('../', import.meta.url)
const ler = (nome) => readFileSync(new URL(nome, raiz), 'utf8').replace(/^\uFEFF/, '')
const CAMPOS = ['quando', 'modelo', 'resposta', 'leitura', 'contexto', 'parte', 'bits', 'carga', 'placa', 'placaGb', 'watts', 'temperatura', 'processador',
  'ram', 'ramTipo', 'ramMhz', 'ramPentes', 'computador', 'energia', 'windows', 'pais', 'cidade', 'freio', 'versao', 'codigo']   // a ordem das colunas da planilha
const MAXIMO = 500

function lerCsv(texto) {
  const linhas = [[]]
  for (const [, aspas, solto, fim] of texto.matchAll(/(?:"((?:[^"]|"")*)"|([^",\r\n]*))(,|\r?\n|$)/g)) {
    linhas.at(-1).push(aspas === undefined ? solto : aspas.replaceAll('""', '"'))
    if (fim !== ',') linhas.push([])
  }
  return linhas.filter((l) => l.length > 1)
}

const modelos = JSON.parse(ler('app/modelos.json')).map((m) => m.nome)
const cidades = {}
for (const l of ler('app/cidades.txt').split(/\r?\n/)) {
  if (!l || l[0] === '#') continue
  const [pais, nome] = l.split('\t');
  (cidades[pais] ??= new Set()).add(nome)
}
const nomePais = new Intl.DisplayNames(['en'], { type: 'region' })

// Uma peça é aceita se for de um fabricante conhecido e cada palavra for conhecida ou tiver número ("RTX", "5800X", "i7-12700H").
const PALAVRAS = new Set(`nvidia geforce rtx gtx gt mx ti super laptop gpu quadro tesla titan ada generation max-q max-p design with amd radeon pro rx xt xtx gre vega graphics
  intel arc iris xe plus uhd hd core ultra gen cpu celeron pentium gold silver xeon atom processor ryzen threadripper epyc athlon ai hx series eight-core six-core
  twelve-core sixteen-core quad-core dual-core w/ qualcomm adreno snapdragon x elite oryon`.split(/\s+/))
const peca = (v) => {
  const limpo = v.replace(/\((R|TM|C)\)/gi, '').replace(/\s+/g, ' ').trim()
  const boa = /^(NVIDIA|AMD|Intel|Qualcomm|Snapdragon|\d\dth Gen Intel)\b/i.test(limpo) &&
    limpo.split(' ').every((p) => PALAVRAS.has(p.toLowerCase()) || /^(?=[a-z-]*\d)[a-z0-9-]{1,12}$/i.test(p) || /^(@|\d\.\d\dGHz)$/.test(p))
  return boa ? limpo : undefined
}
const numero = (minimo, maximo) => (v) => (/^\d{1,7}(\.\d{1,2})?$/.test(v) && +v >= minimo && +v <= maximo ? +v : undefined)
const uma = (...opcoes) => (v) => (opcoes.includes(v) ? v : undefined)

const REGRAS = {
  modelo: uma(...modelos), resposta: numero(0.1, 5000), leitura: numero(1, 200000), contexto: numero(1024, 2000000), parte: numero(0, 100), bits: numero(1, 32),
  carga: numero(0, 3600), placa: peca, placaGb: numero(0, 512), watts: numero(1, 2000), temperatura: numero(1, 130), processador: peca,
  ram: numero(1, 4096), ramTipo: uma('DDR', 'DDR2', 'DDR3', 'DDR4', 'DDR5', 'LPDDR', 'LPDDR2', 'LPDDR3', 'LPDDR4', 'LPDDR5'), ramMhz: numero(100, 20000), ramPentes: numero(1, 64),
  computador: uma('laptop', 'desktop'), energia: uma('plugged in', 'battery', 'battery saver'), freio: uma('yes', 'no'),
  windows: (v) => v.match(/^Windows (\d\d) [\p{L} ]{2,40} \(\d{5}\)$/u)?.[1], versao: (v) => (/^\d{1,2}\.\d{1,2}\.\d{1,2}$/.test(v) ? v : undefined),
  codigo: (v) => (/^[0-9a-f]{16}$/.test(v) ? v : undefined)
}

function conferir(linha) {
  // Devolve a resposta limpa ou o nome do campo recusado.
  const cru = Object.fromEntries(CAMPOS.map((c, i) => [c, (linha[i] ?? '').trim()]))
  const r = {}
  for (const [campo, regra] of Object.entries(REGRAS)) {
    if (cru[campo] === 'not available' && campo !== 'modelo' && campo !== 'resposta') continue
    if (campo === 'codigo' && !cru.codigo) continue   // até a 0.3.7 não havia código
    if ((r[campo] = regra(cru[campo])) === undefined) return campo
  }
  // Só país e cidade são opcionais. O nome do país sai do código: o texto escrito na resposta não é usado.
  if (cru.pais && cru.pais !== 'not informed') {
    const codigo = cru.pais.match(/\(([A-Z]{2})\)$/)?.[1]
    if (!cidades[codigo]) return 'pais'
    r.pais = nomePais.of(codigo)
    if (cru.cidade && cru.cidade !== 'not informed') {
      if (!cidades[codigo].has(cru.cidade)) return 'cidade'
      r.cidade = cru.cidade
    }
  } else if (cru.cidade && cru.cidade !== 'not informed') return 'cidade'
  return r
}

const planilha = lerCsv(readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, ''))
if (planilha[0]?.length !== CAMPOS.length || !planilha[0][1].startsWith('Modelo')) throw new Error('A planilha não veio como esperado. A tabela não foi mudada.')

let aceitas = []
const recusadas = {}
const mesmaMaquina = (a, b) => ['modelo', 'contexto', 'placa', 'processador', 'ram', 'ramTipo', 'ramMhz', 'ramPentes', 'computador'].every((c) => a[c] === b[c])
const mesmoCodigo = (a, b) => a.codigo === b.codigo && ['modelo', 'contexto', 'placa', 'processador'].every((c) => a[c] === b[c])
const mesmoLugar = (a, b) => a.pais === b.pais && a.cidade === b.cidade
const cabeEm = (vago, certo) => !mesmoLugar(vago, certo) && (!vago.pais || (vago.pais === certo.pais && !vago.cidade))   // o mesmo lugar, dito com menos detalhe
for (const linha of planilha.slice(1)) {
  const r = conferir(linha)
  if (typeof r === 'string') { recusadas[r] = (recusadas[r] ?? 0) + 1; continue }
  // O mesmo computador com o mesmo modelo aparece uma vez só, com a resposta mais nova.
  // Com o código, sabe-se que é o mesmo computador. As respostas sem código só se comparam pelas peças.
  const antes = r.codigo && aceitas.find((a) => mesmoCodigo(a, r))
  if (antes) {
    if (cabeEm(r, antes)) Object.assign(r, { pais: antes.pais, cidade: antes.cidade })
    aceitas[aceitas.indexOf(antes)] = r
    continue
  }
  // O envio automático não leva a cidade e nem sempre leva o país: ele atualiza a linha que já diz o lugar, em vez de criar outra.
  // Havendo mais de uma linha possível, não se adivinha qual é.
  const iguais = aceitas.filter((a) => !a.codigo && mesmaMaquina(a, r))
  let lugares = iguais.filter((a) => cabeEm(r, a))
  lugares = lugares.filter((a) => !lugares.some((b) => cabeEm(a, b)))
  if (lugares.length === 1) Object.assign(r, { pais: lugares[0].pais, cidade: lugares[0].cidade })
  aceitas = aceitas.filter((a) => !iguais.includes(a) || !(mesmoLugar(a, r) || cabeEm(a, r)))
  aceitas.push(r)
}

const milhar = (n) => n?.toLocaleString('en-US')
const com = (valor, unidade) => (valor === undefined ? undefined : `${milhar(valor)}${unidade}`)
const junto = (...partes) => partes.filter((p) => p !== undefined).join(', ') || 'not available'
const COLUNAS = {
  Model: (r) => junto(r.modelo, com(r.bits, ' bits')),
  'Answer (tokens/s)': (r) => `**${r.resposta.toFixed(1)}**`,
  'Reading (tokens/s)': (r) => junto(milhar(r.leitura)),
  'Context (tokens)': (r) => junto(milhar(r.contexto)),
  'On the card': (r) => junto(com(r.parte, '%')),
  Loading: (r) => junto(com(r.carga, ' s')),
  'Graphics card': (r) => junto(r.placa, r.placa && com(r.placaGb, ' GB')),
  'During the test': (r) => junto(com(r.temperatura && Math.round(r.temperatura), ' °C'), r.watts && `limit ${Math.round(r.watts)} W`, r.freio === 'yes' ? 'slowed down by heat or power' : undefined),
  Processor: (r) => junto(r.processador),
  Memory: (r) => junto([com(r.ram, ' GB'), r.ramTipo].filter(Boolean).join(' ') || undefined, r.ramMhz && `${r.ramMhz} MHz`, r.ramPentes && `${r.ramPentes} module${r.ramPentes > 1 ? 's' : ''}`),
  Computer: (r) => junto(r.computador, r.energia),
  Windows: (r) => junto(r.windows),
  Place: (r) => (r.pais ? junto(r.cidade, r.pais) : 'not informed'),
  Pangloss: (r) => junto(r.versao)
}
const tabela = [...aceitas].sort((a, b) => modelos.indexOf(a.modelo) - modelos.indexOf(b.modelo) || b.resposta - a.resposta).slice(0, MAXIMO)
const linhaDe = (celulas) => `| ${celulas.join(' | ')} |`
writeFileSync(new URL('SPEED-RESULTS.md', raiz), `# Speed results

Measured by Pangloss on the computers of the people who chose to share. To add yours, open **Show performance** in the menu of the icon next to the clock and click **Share**. No account is needed.

The numbers are sent by users and are not verified one by one. The table is updated once a day. City names: [GeoNames](https://www.geonames.org), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

${tabela.length ? [linhaDe(Object.keys(COLUNAS)), linhaDe(Object.keys(COLUNAS).map(() => '---')), ...tabela.map((r) => linhaDe(Object.values(COLUNAS).map((f) => f(r))))].join('\n') : 'No results yet.'}
`)
console.log(`${tabela.length} na tabela, de ${planilha.length - 1} respostas. Recusadas, por campo: ${JSON.stringify(recusadas)}`)
