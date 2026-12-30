// Servidor MCP do navegador que mantém a mesma janela entre conexões.
// O Open WebUI encerra a conexão sempre que espera um Allow. No modo --isolated do Playwright MCP a janela
// fecha junto e a tarefa recomeça do zero. Aqui a janela pertence a este processo, não à conexão.
// O perfil continua só em memória: nunca usa as contas nem os cookies do Chrome do usuário.
'use strict';
const http = require('http');
const path = require('path');
const crypto = require('crypto');

const cfg = JSON.parse(process.argv[2]);
const pacote = path.dirname(cfg.cli);
const daqui = nome => require(require.resolve(nome, { paths: [pacote] }));
const { createConnection } = require(path.join(pacote, 'index.js'));
const { chromium } = daqui('playwright-core');
const nucleo = path.dirname(require.resolve('playwright-core/package.json', { paths: [pacote] }));
const { StreamableHTTPServerTransport } = require(path.join(nucleo, 'lib', 'utilsBundle'));

const OCIOSA = 60 * 60 * 1000;
const hosts = [`127.0.0.1:${cfg.port}`, `localhost:${cfg.port}`];
let janela;  // promessa do contexto aberto; vazia até a primeira ação e depois que o usuário fecha o Chrome

async function abrir() {
  const navegador = await chromium.launch({ channel: cfg.browser, headless: !!cfg.headless, chromiumSandbox: true });
  try {
    const contexto = await navegador.newContext({ viewport: null });
    // O bloqueio vale também enquanto nenhuma conexão está aberta (esperando o Allow).
    for (const origem of cfg.bloqueados) await contexto.route(`${origem}/**`, r => r.abort('blockedbyclient'));
    // Cada conexão nova começa na primeira aba da lista: a última que o agente abriu ou escolheu vem primeiro.
    const originais = contexto.pages.bind(contexto);
    let atual;
    const seguir = pagina => {
      const frente = pagina.bringToFront.bind(pagina);
      pagina.bringToFront = async (...a) => { const r = await frente(...a); atual = pagina; return r; };
    };
    contexto.on('page', seguir);
    const nova = contexto.newPage.bind(contexto);
    contexto.newPage = async (...a) => (atual = await nova(...a));
    contexto.pages = () => { const p = originais(); return p.includes(atual) ? [atual, ...p.filter(x => x !== atual)] : p; };
    return contexto;
  } catch (erro) {
    await navegador.close().catch(() => {});
    throw erro;
  }
}

function contextoAtual() {
  if (janela) return janela;
  const minha = janela = abrir();
  const esquecer = () => { if (janela === minha) janela = undefined; };
  minha.then(c => {
    c.once('close', () => { esquecer(); c.browser()?.close().catch(() => {}); });
    c.browser().once('disconnected', esquecer);
    // Fechar a última aba fecha a janela do Chrome; a próxima ação abre outra.
  }, esquecer);
  return minha;
}

const opcoes = {
  browser: { browserName: 'chromium', isolated: false },
  codegen: 'none', ignoreRoots: true,
  outputDir: cfg.output_dir, outputMaxSize: 52428800,
  network: { blockedOrigins: cfg.bloqueados },
};
const sessoes = new Map();

async function atender(req, res) {
  const recusar = (codigo, texto) => { res.statusCode = codigo; res.end(texto); };
  // Impede que uma página da internet fale com este servidor pelo navegador do usuário.
  if (!hosts.includes((req.headers.host || '').toLowerCase())) return recusar(403, 'Host not allowed');
  if (req.headers.origin && !hosts.some(h => req.headers.origin === `http://${h}`)) return recusar(403, 'Origin not allowed');
  if (new URL(req.url, 'http://x').pathname !== '/mcp') return recusar(404, 'Not found');
  const id = req.headers['mcp-session-id'];
  if (id) {
    const s = sessoes.get(id);
    if (!s) return recusar(404, 'Session not found');
    s.uso = Date.now();
    return s.transporte.handleRequest(req, res);
  }
  if (req.method !== 'POST') return recusar(400, 'Invalid request');
  const servidor = await createConnection(opcoes, contextoAtual);
  const transporte = new StreamableHTTPServerTransport({
    sessionIdGenerator: () => crypto.randomUUID(),
    onsessioninitialized: novo => { sessoes.set(novo, { transporte, uso: Date.now() }); },
  });
  transporte.onclose = () => { if (transporte.sessionId) sessoes.delete(transporte.sessionId); };
  await servidor.connect(transporte);
  return transporte.handleRequest(req, res);
}

const servidorHttp = http.createServer((req, res) => atender(req, res).catch(erro => {
  console.error(erro);
  if (!res.headersSent) res.statusCode = 500;
  res.end();
}));
servidorHttp.listen(cfg.port, '127.0.0.1');

// Conexões abandonadas sem despedida.
setInterval(() => {
  for (const [id, s] of sessoes) if (Date.now() - s.uso > OCIOSA) { sessoes.delete(id); s.transporte.close().catch(() => {}); }
}, 60000).unref();

let saindo = false;
async function sair() {
  if (saindo) return; saindo = true;
  setTimeout(() => process.exit(0), 5000).unref();
  const c = janela && await janela.catch(() => {});
  await c?.browser()?.close().catch(() => {});
  process.exit(0);
}
for (const sinal of ['SIGINT', 'SIGTERM', 'SIGBREAK', 'SIGHUP']) process.on(sinal, sair);
