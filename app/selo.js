// O selo ao lado do + enquanto a "Pesquisa aprofundada" está ligada. O Open WebUI só mostra a chave dentro do menu;
// sem o selo, dá para mandar uma pesquisa demorada sem perceber. O servicos.py grava este texto no loader.js, o arquivo
// que o Open WebUI deixa vazio para personalização.
(() => {
  const NOME = '', SOBRE = '', ICONE = '', FILTRO = '';   // o servicos.py preenche
  let pagina = null, visto = null, botao = null, ligada = false, vale = false;

  // O Open WebUI guarda o rascunho de cada conversa, com as chaves ligadas, meio segundo depois de cada mudança.
  const rascunhoAtual = () => {
    const [, tipo, id] = location.pathname.split('/');
    return tipo === 'c' && id ? 'chat-input-' + id : tipo === 'folders' && id ? 'chat-input-folder-' + id : 'chat-input';
  };

  const atualizar = () => {
    const botoes = [...document.querySelectorAll('#input-menu-button')].filter(b => b.offsetParent);
    const existente = location.pathname.startsWith('/c/');
    const mudou = location.pathname !== pagina;
    const abriu = botoes[0] && botoes[0] !== botao && !document.getElementById('messages-container');
    if (mudou || abriu) {
      // Uma conversa nova sempre começa com a chave desligada, mesmo quando o rascunho antigo diz que ela está ligada.
      // Por isso, nela o rascunho só vale depois que o menu foi aberto.
      pagina = location.pathname; visto = null; ligada = false; vale = existente;
    }
    if (botoes[0]) botao = botoes[0];
    const texto = sessionStorage.getItem(rascunhoAtual());
    if (texto && texto !== visto) {
      visto = texto;
      if (vale) try { ligada = (JSON.parse(texto).selectedFilterIds || []).includes(FILTRO); } catch { ligada = false; }
    }
    // Com o menu aberto, vale o que ele mostra: na conversa temporária não existe rascunho.
    const noMenu = [...document.querySelectorAll('[role="menuitemcheckbox"]')].find(i => i.textContent.trim() === NOME);
    if (noMenu) { ligada = noMenu.getAttribute('aria-checked') === 'true'; vale = true; }
    // O Open WebUI já mostra um balão ao passar o mouse nesta linha, mas nada indica isso: a bolinha é só o sinal.
    if (noMenu && !document.getElementById('pangloss-info')) {
      const info = document.createElement('span');
      info.id = 'pangloss-info';
      info.setAttribute('role', 'img');
      info.setAttribute('aria-label', SOBRE);
      info.style.cssText = 'flex:none;display:inline-flex;opacity:.65;cursor:help';
      info.innerHTML = '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">' +
        '<circle cx="12" cy="12" r="9.5"/><path d="M12 11v6"/><path d="M12 7.2v.1"/></svg>';
      info.addEventListener('click', e => { e.preventDefault(); e.stopPropagation(); });   // tocar na bolinha não liga a opção
      noMenu.after(info);
    }
    const velho = document.getElementById('pangloss-selo');
    // Com a tela dividida não dá para saber de qual lado é o rascunho: melhor não mostrar do que mostrar no lado errado.
    if (!ligada || botoes.length !== 1) { velho?.remove(); return; }
    let item = botoes[0];
    while (item.parentElement && item.parentElement.childElementCount < 2) item = item.parentElement;
    const barra = item.parentElement;
    if (!barra || velho?.parentElement === barra) return;
    velho?.remove();
    const selo = document.createElement('button');
    selo.id = 'pangloss-selo';
    selo.type = 'button';
    selo.title = SOBRE;
    selo.style.cssText = 'display:inline-flex;align-items:center;gap:6px;margin-left:6px;padding:3px 10px;border-radius:999px;' +
      'background:rgba(37,99,235,.14);color:#2563eb;font-size:13px;line-height:20px;white-space:nowrap;cursor:pointer';
    if (document.documentElement.classList.contains('dark')) selo.style.color = '#93c5fd';
    const figura = document.createElement('span');
    figura.style.cssText = 'width:16px;height:16px;flex:none;background:currentColor;-webkit-mask:url("' + ICONE + '") center/contain no-repeat;mask:url("' + ICONE + '") center/contain no-repeat';
    selo.setAttribute('aria-label', NOME);
    selo.append(figura, innerWidth < 640 ? '' : NOME);   // no celular, só o ícone: o nome esconderia o do modelo
    selo.addEventListener('click', e => { e.preventDefault(); e.stopPropagation(); botoes[0].click(); });   // abre o menu, onde se desliga
    barra.append(selo);
  };
  setInterval(atualizar, 300);
  document.addEventListener('click', () => setTimeout(atualizar, 50), true);
})();
