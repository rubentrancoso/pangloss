// Reconhecimento de voz experimental: carrega o TinyASR oficial (WebAssembly, do Telegram) e os modelos dos idiomas escolhidos.
// Só faz a conta: recebe o som do voz.py pela entrada padrão e devolve uma linha JSON. Não abre porta nem usa a internet.
// Pedido: 4 bytes com o tamanho + som mono de 16 kHz em float32. Fechou a entrada, o programa termina.
'use strict'
const fs = require('node:fs')
const path = require('node:path')

const { pasta, arquivos, linguas } = JSON.parse(process.argv[2])   // linguas: [{id, codigo, modelo}]; arquivos: nome -> nome no disco
const ler = nome => fs.readFileSync(path.join(pasta, arquivos[nome]))

const x = new WebAssembly.Instance(new WebAssembly.Module(ler('tinyasr.wasm')), { env: { now: () => performance.now() / 1000 } }).exports
const memoria = () => new Uint8Array(x.memory.buffer)
const guardar = b => { const p = x.tinyasr_alloc(b.length); memoria().set(b, p); return [p, b.length] }
const soltar = ([p, n]) => x.tinyasr_dealloc(p, n)
const bytes = a => new Uint8Array(a.buffer, a.byteOffset, a.byteLength)
function texto(p) {
  const m = memoria()
  let fim = p
  while (m[fim]) fim++
  return Buffer.from(m.subarray(p, fim)).toString('utf8')
}
// As funções do TinyASR escrevem o motivo da falha num espaço que quem chama reserva.
function tentar(faz) {
  const aviso = x.tinyasr_alloc(512)
  memoria()[aviso] = 0
  const p = faz(aviso, 512)
  const motivo = texto(aviso)
  x.tinyasr_dealloc(aviso, 512)
  if (!p) throw new Error(motivo || 'TinyASR')
  return p
}

const modelos = {}
{
  const vad = guardar(ler('silero_vad.onnx'))
  const pontos = guardar(ler('tinypar.tpar'))
  for (const nome of new Set(linguas.map(l => l.modelo))) {
    const m = guardar(ler(nome))
    modelos[nome] = tentar((aviso, n) => x.tinyasr_load(m[0], m[1], vad[0], vad[1], aviso, n))
    soltar(m)
    const aviso = x.tinyasr_alloc(256)
    x.tinyasr_set_para(modelos[nome], pontos[0], pontos[1], aviso, 256)
    x.tinyasr_dealloc(aviso, 256)
  }
  soltar(vad)
  soltar(pontos)
}

// Só com mais de um idioma marcado é preciso descobrir qual foi falado, e só entre os marcados.
let detector = 0
const conhecidas = []
if (linguas.length > 1) {
  const m = guardar(ler('tinylid.bin'))
  detector = x.tinylid_load(m[0], m[1])
  soltar(m)
  if (!detector) throw new Error('tinylid')
  for (let i = 0; i < x.tinylid_num_languages(detector); i++) conhecidas.push(texto(x.tinylid_language(detector, i)))
}
function idioma(som) {
  if (!detector) return linguas[0]
  const a = guardar(bytes(som))
  const s = x.tinyasr_alloc(conhecidas.length * 4)
  const erro = x.tinylid_predict(detector, a[0], som.length, 16000, 0, s)
  const chances = new Float32Array(x.memory.buffer, s, conhecidas.length).slice()
  soltar(a)
  x.tinyasr_dealloc(s, conhecidas.length * 4)
  if (erro) return linguas[0]
  const nota = l => chances[conhecidas.indexOf(l.id)] ?? 0
  return linguas.reduce((melhor, l) => (nota(l) > nota(melhor) ? l : melhor))
}

function escrever(som) {
  const l = idioma(som)
  const codigo = guardar(Buffer.from(l.codigo + '\0'))
  const f = tentar((aviso, n) => x.tinyasr_file_new(modelos[l.modelo], codigo[0], 1, aviso, n))
  soltar(codigo)
  let saida = ''
  const colher = () => {
    for (let r; (r = x.tinyasr_file_next(f));) for (const p of JSON.parse(texto(r))) saida += (saida && !p.join && !/\n$/.test(saida) && p.text.trim() ? ' ' : '') + p.text
  }
  for (let i = 0; i < som.length; i += 80000) {
    const parte = som.subarray(i, i + 80000)
    const a = guardar(bytes(parte))
    x.tinyasr_file_push(f, a[0], parte.length)
    soltar(a)
    colher()
  }
  x.tinyasr_file_finish(f)
  colher()
  x.tinyasr_file_free(f)
  return { texto: saida, idioma: l.id }
}

const responder = r => process.stdout.write(JSON.stringify(r) + '\n')
responder({ pronto: true })
let chegou = Buffer.alloc(0)
process.stdin.on('data', d => {
  chegou = Buffer.concat([chegou, d])
  while (chegou.length >= 4 && chegou.length >= 4 + chegou.readUInt32LE(0)) {
    const n = chegou.readUInt32LE(0)
    const som = new Float32Array(new Uint8Array(chegou.subarray(4, 4 + n)).buffer)
    chegou = chegou.subarray(4 + n)
    try { responder(som.length < 640 ? { texto: '' } : escrever(som)) } catch (e) { responder({ erro: String(e.message || e) }) }
  }
})
process.stdin.on('end', () => process.exit(0))
