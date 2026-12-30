// Ícone do Pangloss ao lado do relógio. Mostra se ele está ligado, abre a conversa e o painel,
// e pede ao app\servicos.py para religar o que tiver caído. Avisa quando há versão nova e, se a pessoa aceitar, a instala. Cada instalação tem o seu; dois não abrem na mesma pasta.
// Não precisa de administrador. Compilado por gerar-instalador.ps1 com o compilador que já vem no Windows (C# 5).
using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Win32;
using Windows.Data.Xml.Dom;
using Windows.UI.Notifications;

[assembly: AssemblyTitle("Pangloss")]
[assembly: AssemblyProduct("Pangloss")]

static class Programa {
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

    [STAThread]
    static int Main() {
        string raiz = Path.GetDirectoryName(Path.GetDirectoryName(Application.ExecutablePath));
        // O mesmo nome é montado em comum.ps1 (Stop-Bandeja).
        string nome = "Pangloss " + raiz.ToLowerInvariant().Replace('\\', '/');
        bool novo;
        using (var unica = new Mutex(true, nome, out novo)) {
            if (!novo) return 0;
            Environment.CurrentDirectory = Environment.SystemDirectory;   // não segurar a pasta da instalação
            SetProcessDPIAware();
            Application.EnableVisualStyles();
            using (var fechar = new EventWaitHandle(false, EventResetMode.AutoReset, nome + " fechar"))
                Application.Run(new Bandeja(raiz, nome, fechar));
        }
        return 0;
    }
}

// Do "sim" até a janela do atualizador aparecer: mostra o download e avisa que o instalador vai começar.
sealed class Andamento : Form {
    readonly Label fala;
    readonly ProgressBar barra;

    public Andamento(string nome, Icon icone, string titulo, string texto) {
        SuspendLayout();
        AutoScaleDimensions = new SizeF(96, 96); AutoScaleMode = AutoScaleMode.Dpi;
        Text = nome; Icon = icone; BackColor = Color.White; Font = new Font("Segoe UI", 10);
        FormBorderStyle = FormBorderStyle.FixedSingle; ControlBox = false; StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(440, 142);
        Controls.Add(new Label { Text = titulo, Location = new Point(20, 16), Size = new Size(400, 28), Font = new Font("Segoe UI Semibold", 12) });
        Controls.Add(barra = new ProgressBar { Location = new Point(20, 54), Size = new Size(400, 18), Maximum = 1000, Style = ProgressBarStyle.Marquee });
        Controls.Add(fala = new Label { Text = texto, Location = new Point(20, 82), Size = new Size(400, 46) });
        ResumeLayout(false); PerformAutoScale();
    }

    // Pode ser chamado de qualquer linha de execução. Sem medida (menos de zero), a barra só se mexe.
    public void Passo(string texto, int milesimos) {
        try {
            BeginInvoke((Action)delegate {
                fala.Text = texto;
                barra.Style = milesimos < 0 ? ProgressBarStyle.Marquee : ProgressBarStyle.Continuous;
                if (milesimos >= 0) barra.Value = Math.Min(1000, milesimos);
            });
        } catch (InvalidOperationException) { }   // a janela já fechou
    }
}

sealed class Bandeja : ApplicationContext {
    const string ChaveInicio = @"Software\Microsoft\Windows\CurrentVersion\Run";
    // Onde ficam as versões publicadas. É uma leitura pública: não manda nada sobre a pessoa nem sobre o computador.
    const string UltimaVersao = "https://api.github.com/repos/rubentrancoso/pangloss/releases/latest";
    const string BaixarDe = "https://github.com/rubentrancoso/pangloss/releases/download/";
    const string NomeInstalador = "PanglossSetup.exe";
    const string IdAvisos = "Pangloss";   // o mesmo das janelas, em comum.ps1; o desinstalar.ps1 apaga o registro dele
    const long MaiorInstalador = 200L * 1024 * 1024;
    [DllImport("user32.dll")] static extern bool DestroyIcon(IntPtr h);
    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int processo);

    sealed class Resultado { public int Codigo; public string Saida = "", Erro = ""; }
    sealed class Novidade { public Version Versao; public string Endereco, Sha256; }

    readonly string raiz, nome, dados;
    readonly Dictionary<string, object> textos;
    readonly string lingua;
    readonly NotifyIcon icone;
    readonly Icon verde, amarelo, vermelho, cinza;
    readonly ToolStripMenuItem estado, placa, conversa, funcoes, novidade, otimizar, chave, inicio, sair;
    readonly System.Windows.Forms.Timer relogio, procura;
    readonly Version versao;
    readonly SynchronizationContext tela;
    object aviso;   // a notificação na tela: guardada para o clique continuar chegando
    Novidade nova;
    Version avisada;
    bool conferindo, agindo, estavaBem, balaoDaNova, perguntando;
    int vez, falhas, semResposta;
    DateTime esperar = DateTime.MinValue;

    public Bandeja(string raiz, string nome, WaitHandle fechar) {
        this.raiz = raiz; this.nome = nome; dados = Path.Combine(raiz, "dados");
        textos = Ler(Path.Combine(raiz, @"app\textos.json"));
        var config = Ler(Path.Combine(dados, "config.json"));
        object l = null;
        if (config != null) config.TryGetValue("idioma", out l);
        lingua = l as string ?? "en";
        object v = null;
        var versoes = Ler(Path.Combine(raiz, @"app\versoes.json"));
        if (versoes != null) versoes.TryGetValue("produto", out v);
        Version.TryParse(v as string, out versao);

        verde = Desenhar(Color.LimeGreen); amarelo = Desenhar(Color.Gold); vermelho = Desenhar(Color.Red); cinza = Desenhar(Color.DarkGray);
        var menu = new ContextMenuStrip();
        menu.Items.Add(new ToolStripMenuItem(T("produto") + (versao == null ? "" : " " + versao)) { Enabled = false });
        menu.Items.Add(estado = new ToolStripMenuItem(T("painel.conferindo")) { Enabled = false });
        menu.Items.Add(placa = new ToolStripMenuItem("") { Enabled = false, Visible = false });
        menu.Items.Add(novidade = new ToolStripMenuItem("", null, delegate { Atualizar(); }) { Visible = false });
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(conversa = new ToolStripMenuItem(T("painel.abrir"), null, delegate { Abrir(); }) { Font = new Font(menu.Font, FontStyle.Bold) });
        menu.Items.Add(funcoes = new ToolStripMenuItem(T("bandeja.funcoes"), null, async delegate { await Script("painel.ps1"); }));
        menu.Items.Add(new ToolStripMenuItem(T("bandeja.desempenho"), null, async delegate { await Script("desempenho.ps1"); }));
        menu.Items.Add(new ToolStripMenuItem(T("bandeja.diagnostico"), null, async delegate { await Script("diagnostico.ps1"); }) { ToolTipText = T("bandeja.diagnostico_quando") });
        menu.Items.Add(otimizar = new ToolStripMenuItem(T("bandeja.otimizar"), null, delegate { Otimizar(); }));
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(chave = new ToolStripMenuItem(T("botao.ligar"), null, delegate { Alternar(); }));
        menu.Items.Add(inicio = new ToolStripMenuItem(T("bandeja.inicio"), null, delegate { MudarInicio(); }));
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(sair = new ToolStripMenuItem(T("bandeja.sair"), null, delegate { DesligarESair(); }));
        menu.Opening += delegate {
            chave.Text = T(Ligada() == null ? "botao.ligar" : "botao.desligar");
            inicio.Checked = !File.Exists(SemInicio);
            OlharPlaca();
            conversa.Enabled = novidade.Enabled = chave.Enabled = otimizar.Enabled = sair.Enabled = !agindo;
        };
        icone = new NotifyIcon { ContextMenuStrip = menu, Visible = true };
        icone.DoubleClick += delegate { Abrir(); };
        icone.BalloonTipClicked += delegate { if (balaoDaNova) Atualizar(); };
        Mostrar(amarelo, "painel.conferindo");

        try { if (!File.Exists(SemInicio)) Registrar(true); } catch (Exception) { }
        tela = SynchronizationContext.Current;
        ThreadPool.RegisterWaitForSingleObject(fechar, delegate { tela.Post(delegate { ExitThread(); }, null); }, null, -1, true);
        if (config == null || !config.ContainsKey("escolhido")) Avisar(T("bandeja.aqui"), ToolTipIcon.Info);
        relogio = new System.Windows.Forms.Timer { Interval = 10000 };
        relogio.Tick += delegate { Conferir(); };
        relogio.Start();
        Conferir();
        // A primeira procura espera a internet do computador recém-ligado; depois, de 15 em 15 minutos.
        procura = new System.Windows.Forms.Timer { Interval = 20000 };
        procura.Tick += delegate { Procurar(); };
        procura.Start();
    }

    string SemInicio { get { return Path.Combine(dados, "sem-inicio"); } }

    static Dictionary<string, object> Ler(string caminho) {
        // Lê sem trancar o arquivo para quem estiver gravando.
        try {
            using (var f = new FileStream(caminho, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var r = new StreamReader(f, Encoding.UTF8))
                return new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(r.ReadToEnd());
        } catch (Exception) { return null; }
    }

    string T(string qual) {
        object v, frase;
        if (textos == null || !textos.TryGetValue(qual, out v)) return qual;
        var linguas = (Dictionary<string, object>)v;
        return (linguas.TryGetValue(lingua, out frase) || linguas.TryGetValue("en", out frase)) ? (string)frase : qual;
    }

    static Icon Desenhar(Color cor) {
        // O ícone do programa, feito no tamanho exato do relógio (reduzir um maior deixa borrado), com a bolinha do estado no canto.
        float t = SystemInformation.SmallIconSize.Width, canto = t * 0.44f, bola = t * 0.44f, borda = t / 16, x = t - bola;
        using (var figura = new Bitmap((int)t, (int)t)) {
            using (var g = Graphics.FromImage(figura))
            using (var quadro = new GraphicsPath())
            using (var estrela = new GraphicsPath())
            using (var fundo = new LinearGradientBrush(new PointF(0, 0), new PointF(t, t), Color.FromArgb(124, 58, 237), Color.FromArgb(14, 116, 214)))
            using (var escuro = new SolidBrush(Color.FromArgb(32, 32, 32)))
            using (var tinta = new SolidBrush(cor)) {
                g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                quadro.AddArc(0, 0, canto, canto, 180, 90); quadro.AddArc(t - canto, 0, canto, canto, 270, 90);
                quadro.AddArc(t - canto, t - canto, canto, canto, 0, 90); quadro.AddArc(0, t - canto, canto, canto, 90, 90);
                quadro.CloseFigure(); g.FillPath(fundo, quadro);
                // A estrela fica acima e à esquerda, para a bolinha não a cobrir, e mais cheia, para se ver bem pequena.
                float c = t * 0.42f, r = t * 0.40f, f = r * 0.26f;
                estrela.AddBezier(c, c - r, c, c - f, c + f, c, c + r, c); estrela.AddBezier(c + r, c, c + f, c, c, c + f, c, c + r);
                estrela.AddBezier(c, c + r, c, c + f, c - f, c, c - r, c); estrela.AddBezier(c - r, c, c - f, c, c, c - f, c, c - r);
                g.FillPath(Brushes.White, estrela);
                g.FillEllipse(escuro, x - borda, x - borda, bola + 2 * borda, bola + 2 * borda);
                g.FillEllipse(tinta, x, x, bola, bola);
            }
            IntPtr h = figura.GetHicon();
            try { using (var i = Icon.FromHandle(h)) return (Icon)i.Clone(); } finally { DestroyIcon(h); }
        }
    }

    void Mostrar(Icon qual, string texto) {
        estado.Text = T(texto);
        icone.Icon = qual;
        string dica = T(texto).Contains(T("produto")) ? T(texto) : T("produto") + ": " + T(texto);
        icone.Text = dica.Length > 63 ? dica.Substring(0, 63) : dica;   // limite do Windows
    }

    void Avisar(string texto, ToolTipIcon tipo) {
        balaoDaNova = false;
        icone.ShowBalloonTip(10000, T("produto"), texto.Length > 250 ? texto.Substring(0, 250) : texto, tipo);
    }

    // Os endereços que precisam responder, ou nada se o usuário desligou.
    string[] Ligada() {
        string caminho = Path.Combine(dados, "ligado.json");
        for (int i = 0; File.Exists(caminho); i++) {
            var lista = Ler(caminho);
            if (lista != null) return lista.Values.OfType<string>().ToArray();
            if (i == 5) return new string[0];
            Thread.Sleep(30);   // sendo trocado neste instante
        }
        return null;
    }

    static bool Responde(string endereco, bool completo) {
        var uri = new Uri(endereco);
        try {
            if (!completo) {
                // Só bate na porta: não enche os registros dos programas.
                using (var t = new TcpClient()) return t.ConnectAsync(uri.Host, uri.Port).Wait(3000);
            }
            var pedido = (HttpWebRequest)WebRequest.Create(uri);
            pedido.Proxy = null; pedido.Timeout = 5000; pedido.KeepAlive = false;
            using (var r = (HttpWebResponse)pedido.GetResponse()) return r.StatusCode == HttpStatusCode.OK;
        } catch (WebException e) {
            // Servidor de ferramentas recusa um pedido sem sessão: isso já prova que está de pé.
            using (var r = e.Response as HttpWebResponse) return r != null && uri.AbsolutePath == "/mcp" && (int)r.StatusCode < 500;
        } catch (Exception) { return false; }
    }

    async void Conferir() {
        if (conferindo || agindo) return;
        conferindo = true;
        try {
            if (!File.Exists(Path.Combine(raiz, ".pangloss"))) { ExitThread(); return; }
            string[] lista = Ligada();
            if (lista == null) { estavaBem = false; falhas = 0; esperar = DateTime.MinValue; Mostrar(cinza, "painel.desligada"); return; }
            bool completo = !estavaBem || ++vez % 6 == 0;
            bool bem = await Task.Run(() => lista.AsParallel().All(u => Responde(u, completo)));
            if (agindo) return;
            if (bem) { estavaBem = true; falhas = 0; Mostrar(verde, "painel.ligada"); return; }
            if (DateTime.UtcNow < esperar) return;
            if (falhas < 3) Mostrar(amarelo, "bandeja.religando");
            var r = await Servicos("vigiar");
            if (agindo || r.Codigo == 3) return;   // outra tarefa em andamento: olha de novo daqui a pouco
            if (r.Codigo != 0) {
                falhas++;
                esperar = DateTime.UtcNow.AddMinutes(Math.Min(15, 1 << Math.Min(falhas - 1, 4)));
                if (falhas >= 3) Mostrar(vermelho, "bandeja.parada");
                if (falhas == 3) Avisar(T("bandeja.nao_voltou"), ToolTipIcon.Warning);
                return;
            }
            if (Ligada() == null) { Mostrar(cinza, "painel.desligada"); return; }
            // Quando o computador acabou de ligar, religar é o esperado: só avisa se estava tudo bem antes.
            if (estavaBem && r.Saida.Trim().Length > 0) Avisar(T("bandeja.voltou"), ToolTipIcon.Info);
            estavaBem = true; falhas = 0; Mostrar(verde, "painel.ligada");
        } finally { conferindo = false; }
    }

    static Task<Resultado> Rodar(string programa, string argumentos, bool ler) {
        return Task.Run(() => {
            try {
                var i = new ProcessStartInfo(programa, argumentos) { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = ler, RedirectStandardError = ler, WorkingDirectory = Environment.SystemDirectory };
                if (ler) i.StandardOutputEncoding = i.StandardErrorEncoding = new UTF8Encoding(false);
                using (var p = Process.Start(i)) {
                    var r = new Resultado();
                    if (ler) { var erro = p.StandardError.ReadToEndAsync(); r.Saida = p.StandardOutput.ReadToEnd(); r.Erro = erro.Result.Trim(); }
                    p.WaitForExit();
                    r.Codigo = p.ExitCode;
                    return r;
                }
            } catch (Exception e) { return new Resultado { Codigo = 1, Erro = e.Message }; }
        });
    }

    Task<Resultado> Servicos(string acao) {
        return Rodar(Path.Combine(raiz, @"programas\webui\Scripts\python.exe"), "-I \"" + Path.Combine(raiz, @"app\servicos.py") + "\" " + acao, true);
    }

    Task<Resultado> Script(string qual) {
        // Sem ler a saída: a janela da conversa a manteria aberta.
        return Rodar(Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
            "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + Path.Combine(raiz, "app", qual) + "\"", false);
    }

    async Task<bool> Agir(Func<Task<Resultado>> tarefa, string texto) {
        if (agindo) return false;
        agindo = true;
        Mostrar(amarelo, texto);
        var r = new Resultado { Codigo = 1 };
        try { r = await tarefa(); } finally { agindo = false; }
        if (r.Codigo != 0 && r.Erro.Length > 0) Avisar(r.Erro, ToolTipIcon.Warning);
        estavaBem = false; falhas = 0; esperar = DateTime.MinValue;
        Conferir();
        return r.Codigo == 0;
    }

    async void Abrir() {
        var config = Ler(Path.Combine(dados, "config.json"));
        if (Ligada() == null && config != null && config.ContainsKey("escolhido") && !agindo) Avisar(T("painel.ligando"), ToolTipIcon.Info);
        await Agir(() => Script("abrir.ps1"), "bandeja.trabalhando");
    }

    // A linha do menu que diz se a placa de vídeo está em uso. Só é conferida quando o menu abre.
    async void OlharPlaca() {
        if (Ligada() == null) { placa.Visible = false; return; }
        var r = await Servicos("placa curta");
        placa.Text = r.Saida.Trim();
        placa.Visible = r.Codigo == 0 && placa.Text.Length > 0;
    }

    async void Alternar() {
        bool ligar = Ligada() == null;
        await Agir(() => Servicos(ligar ? "iniciar" : "parar"), "bandeja.trabalhando");
    }

    // Mede tudo outra vez: depois de trocar o driver ou a placa, de ligar na tomada ou de fechar o que ocupava a placa.
    async void Otimizar() {
        if (agindo || !Perguntar(T("bandeja.otimizar_confirmar"))) return;
        string medido = "";
        if (!await Agir(async () => { var r = await Servicos("otimizar"); medido = r.Saida.Trim(); return r; }, "painel.otimizando")) return;
        using (var frente = new Form { TopMost = true })
            MessageBox.Show(frente, medido, T("produto"), MessageBoxButtons.OK, MessageBoxIcon.Information);
    }

    bool Perguntar(string texto) {
        using (var frente = new Form { TopMost = true })   // sem isto a pergunta pode abrir atrás das outras janelas
            return MessageBox.Show(frente, texto, T("produto"), MessageBoxButtons.OKCancel, MessageBoxIcon.Question) == DialogResult.OK;
    }

    async void DesligarESair() {
        if (await Agir(() => Servicos("parar"), "bandeja.trabalhando")) ExitThread();
    }

    static HttpWebRequest Pedir(string endereco) {
        ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
        var pedido = (HttpWebRequest)WebRequest.Create(endereco);
        pedido.UserAgent = "Pangloss"; pedido.Timeout = 30000; pedido.ReadWriteTimeout = 60000;
        return pedido;
    }

    // A última versão publicada, ou nada se não houver internet ou se a resposta não for a esperada.
    static Novidade Buscar() {
        try {
            Dictionary<string, object> d;
            using (var r = Pedir(UltimaVersao).GetResponse())
            using (var t = new StreamReader(r.GetResponseStream(), Encoding.UTF8))
                d = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(t.ReadToEnd());
            if ((bool)d["draft"] || (bool)d["prerelease"]) return null;
            var n = new Novidade { Versao = Version.Parse(((string)d["tag_name"]).TrimStart('v')) };
            foreach (Dictionary<string, object> a in (IEnumerable)d["assets"]) {
                string soma = a["digest"] as string, de = a["browser_download_url"] as string;
                if ((string)a["name"] != NomeInstalador || soma == null || !soma.StartsWith("sha256:") || de == null || !de.StartsWith(BaixarDe)) continue;
                n.Endereco = de; n.Sha256 = soma.Substring(7);
                return n;
            }
        } catch (Exception) { }
        return null;
    }

    async void Procurar() {
        if (versao == null || agindo) return;
        procura.Interval = 60000;
        var n = await Task.Run(() => Buscar());
        if (n == null && ++semResposta < 5) return;   // ainda sem internet: tenta de novo em um minuto
        semResposta = 0;
        procura.Interval = 15 * 60000;
        if (n == null) return;
        // Uma atualização que foi interrompida (faltou luz, por exemplo) é oferecida de novo.
        bool interrompida = File.Exists(Path.Combine(raiz, @"antes\em-andamento"));
        if (n.Versao < versao || (n.Versao == versao && !interrompida)) { nova = null; novidade.Visible = false; TirarNotificacao(); return; }
        nova = n;
        novidade.Text = string.Format(T("bandeja.atualizar"), n.Versao);
        novidade.Visible = true;
        if (agindo || n.Versao.Equals(avisada)) return;   // um aviso por versão; depois fica só no menu
        avisada = n.Versao;
        try { Notificar(n.Versao); }
        catch (Exception) {
            // Sem as notificações do Windows, fica o balão do ícone, que some sozinho em segundos.
            Avisar(string.Format(T("bandeja.nova"), n.Versao), ToolTipIcon.Info);
            balaoDaNova = true;
        }
    }

    string MarcaDoAviso { get { return "p" + raiz.ToLowerInvariant().GetHashCode().ToString("x"); } }   // uma por instalação

    // Notificação do Windows com botões. Fica na tela até a pessoa responder: para isso o Windows exige um botão "background".
    void Notificar(Version v) {
        using (var k = Registry.CurrentUser.CreateSubKey(@"Software\Classes\AppUserModelId\" + IdAvisos)) {
            k.SetValue("DisplayName", T("produto"));
            k.SetValue("IconUri", Path.Combine(raiz, @"app\icone.ico"));
        }
        Func<string, string> x = System.Security.SecurityElement.Escape;
        var d = new XmlDocument();
        d.LoadXml("<toast scenario=\"reminder\" launch=\"atualizar\"><visual><binding template=\"ToastGeneric\"><text>" + x(string.Format(T("bandeja.nova_titulo"), v)) +
            "</text><text>" + x(T("bandeja.nova_texto")) + "</text></binding></visual><actions><action content=\"" + x(T("bandeja.nova_sim")) +
            "\" arguments=\"atualizar\" activationType=\"background\"/><action content=\"" + x(T("bandeja.nova_depois")) + "\" arguments=\"dismiss\" activationType=\"system\"/></actions></toast>");
        var t = new ToastNotification(d) { Tag = MarcaDoAviso, Group = "atualizacao" };
        t.Activated += (quem, e) => {   // o Windows também avisa quando se clica em "Depois"
            var clique = e as ToastActivatedEventArgs;
            if (clique == null || clique.Arguments != "dismiss") tela.Post(delegate { Atualizar(); }, null);
        };
        ToastNotificationManager.CreateToastNotifier(IdAvisos).Show(t);
        aviso = t;
    }

    // Depois de respondida, com o ícone fechado ou já na versão nova, a notificação não serve mais.
    void TirarNotificacao() {
        aviso = null;
        try { ToastNotificationManager.History.Remove(MarcaDoAviso, "atualizacao", IdAvisos); } catch (Exception) { }
    }

    async void Atualizar() {
        var n = nova;
        if (n == null || agindo || perguntando) return;
        balaoDaNova = false;
        TirarNotificacao();
        perguntando = true;
        try { if (!Perguntar(string.Format(T("bandeja.confirmar"), n.Versao))) return; } finally { perguntando = false; }
        if (agindo) return;
        using (var j = new Andamento(T("produto"), Icon.ExtractAssociatedIcon(Application.ExecutablePath), string.Format(T("bandeja.atualizando"), n.Versao), T("bandeja.conectando"))) {
            j.TopMost = true; j.Show(); j.Activate(); j.TopMost = false;   // aparece na frente, mas não cobre a janela do atualizador
            if (!await Agir(() => Task.Run(() => Baixar(n, j.Passo)), "bandeja.baixando"))
                MessageBox.Show(j.IsDisposed ? null : j, T("bandeja.nao_baixou"), T("produto"), MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }
    }

    // Baixa, confere e abre o instalador novo, que faz a troca na mesma pasta. Este ícone é fechado por ele.
    Resultado Baixar(Novidade n, Action<string, int> passo) {
        string pasta = Path.Combine(raiz, @"cache\nova"), destino = Path.Combine(pasta, NomeInstalador);
        try {
            Directory.CreateDirectory(pasta);
            using (var r = Pedir(n.Endereco).GetResponse())
            using (var de = r.GetResponseStream())
            using (var para = File.Create(destino)) {
                var parte = new byte[81920];
                long total = 0, tamanho = r.ContentLength;
                var ritmo = Stopwatch.StartNew();
                for (int lidos; (lidos = de.Read(parte, 0, parte.Length)) > 0; ) {
                    if ((total += lidos) > MaiorInstalador) throw new InvalidDataException();
                    para.Write(parte, 0, lidos);
                    if (ritmo.ElapsedMilliseconds < 50 && total != tamanho) continue;
                    ritmo.Restart();
                    if (tamanho > 0) passo(string.Format(T("bandeja.progresso"), total / 1024, tamanho / 1024), (int)(total * 1000 / tamanho));
                }
            }
            passo(T("bandeja.vai_abrir"), 1000);
            string soma;
            using (var sha = SHA256.Create())
            using (var f = File.OpenRead(destino)) soma = BitConverter.ToString(sha.ComputeHash(f)).Replace("-", "");
            if (!soma.Equals(n.Sha256, StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException();
            var i = new ProcessStartInfo(destino) { UseShellExecute = false, WorkingDirectory = Environment.SystemDirectory };
            i.EnvironmentVariables["PANGLOSS_PASTA"] = raiz;
            i.EnvironmentVariables["PANGLOSS_ATUALIZAR"] = "1";
            i.EnvironmentVariables["PANGLOSS_SEM_ABERTURA"] = "1";   // a janela de andamento já está na tela
            AllowSetForegroundWindow(-1);
            // Ele só termina depois que a janela do atualizador apareceu: aí esta pode sumir.
            using (var p = Process.Start(i)) p.WaitForExit(120000);
            return new Resultado();
        } catch (Exception) {
            try { File.Delete(destino); } catch (Exception) { }
            return new Resultado { Codigo = 1 };   // quem mostra o erro é o Atualizar
        }
    }

    void Registrar(bool sim) {
        using (var k = Registry.CurrentUser.CreateSubKey(ChaveInicio)) {
            if (sim) k.SetValue(nome, "\"" + Application.ExecutablePath + "\""); else k.DeleteValue(nome, false);
        }
    }

    void MudarInicio() {
        try {
            bool ligar = File.Exists(SemInicio);
            if (ligar) File.Delete(SemInicio); else File.WriteAllText(SemInicio, "");
            Registrar(ligar);
        } catch (Exception e) { Avisar(e.Message, ToolTipIcon.Warning); }
    }

    protected override void ExitThreadCore() {
        if (relogio != null) relogio.Stop();
        if (procura != null) procura.Stop();
        TirarNotificacao();
        icone.Visible = false; icone.Dispose();
        base.ExitThreadCore();
    }
}
