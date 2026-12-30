// Ícone do Pangloss ao lado do relógio. Mostra se ele está ligado, abre a conversa e o painel,
// e pede ao app\servicos.py para religar o que tiver caído. Cada instalação tem o seu; dois não abrem na mesma pasta.
// Não precisa de administrador. Compilado por gerar-instalador.ps1 com o compilador que já vem no Windows (C# 5).
using System;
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
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Win32;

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

sealed class Bandeja : ApplicationContext {
    const string ChaveInicio = @"Software\Microsoft\Windows\CurrentVersion\Run";
    [DllImport("user32.dll")] static extern bool DestroyIcon(IntPtr h);

    sealed class Resultado { public int Codigo; public string Saida = "", Erro = ""; }

    readonly string raiz, nome, dados;
    readonly Dictionary<string, object> textos;
    readonly string lingua;
    readonly NotifyIcon icone;
    readonly Icon verde, amarelo, vermelho, cinza;
    readonly ToolStripMenuItem estado, conversa, funcoes, chave, inicio, sair;
    readonly System.Windows.Forms.Timer relogio;
    bool conferindo, agindo, estavaBem;
    int vez, falhas;
    DateTime esperar = DateTime.MinValue;

    public Bandeja(string raiz, string nome, WaitHandle fechar) {
        this.raiz = raiz; this.nome = nome; dados = Path.Combine(raiz, "dados");
        textos = Ler(Path.Combine(raiz, @"app\textos.json"));
        var config = Ler(Path.Combine(dados, "config.json"));
        object l = null;
        if (config != null) config.TryGetValue("idioma", out l);
        lingua = l as string ?? "en";

        verde = Desenhar(Color.LimeGreen); amarelo = Desenhar(Color.Gold); vermelho = Desenhar(Color.Red); cinza = Desenhar(Color.Gray);
        var menu = new ContextMenuStrip();
        menu.Items.Add(new ToolStripMenuItem(T("produto")) { Enabled = false });
        menu.Items.Add(estado = new ToolStripMenuItem(T("painel.conferindo")) { Enabled = false });
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(conversa = new ToolStripMenuItem(T("painel.abrir"), null, delegate { Abrir(); }) { Font = new Font(menu.Font, FontStyle.Bold) });
        menu.Items.Add(funcoes = new ToolStripMenuItem(T("bandeja.funcoes"), null, async delegate { await Script("painel.ps1"); }));
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(chave = new ToolStripMenuItem(T("botao.ligar"), null, delegate { Alternar(); }));
        menu.Items.Add(inicio = new ToolStripMenuItem(T("bandeja.inicio"), null, delegate { MudarInicio(); }));
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(sair = new ToolStripMenuItem(T("bandeja.sair"), null, delegate { DesligarESair(); }));
        menu.Opening += delegate {
            chave.Text = T(Ligada() == null ? "botao.ligar" : "botao.desligar");
            inicio.Checked = !File.Exists(SemInicio);
            conversa.Enabled = chave.Enabled = sair.Enabled = !agindo;
        };
        icone = new NotifyIcon { ContextMenuStrip = menu, Visible = true };
        icone.DoubleClick += delegate { Abrir(); };
        Mostrar(amarelo, "painel.conferindo");

        try { if (!File.Exists(SemInicio)) Registrar(true); } catch (Exception) { }
        var tela = SynchronizationContext.Current;
        ThreadPool.RegisterWaitForSingleObject(fechar, delegate { tela.Post(delegate { ExitThread(); }, null); }, null, -1, true);
        if (config == null || !config.ContainsKey("escolhido")) Avisar(T("bandeja.aqui"), ToolTipIcon.Info);
        relogio = new System.Windows.Forms.Timer { Interval = 10000 };
        relogio.Tick += delegate { Conferir(); };
        relogio.Start();
        Conferir();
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

    Icon Desenhar(Color cor) {
        // O ícone do programa com uma bolinha no canto.
        using (var original = new Icon(Path.Combine(raiz, @"app\icone.ico"), 32, 32))
        using (var figura = new Bitmap(32, 32)) {
            using (var g = Graphics.FromImage(figura)) {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.DrawIcon(original, new Rectangle(0, 0, 32, 32));
                g.FillEllipse(Brushes.White, 14, 14, 18, 18);
                using (var tinta = new SolidBrush(cor)) g.FillEllipse(tinta, 16, 16, 14, 14);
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

    async void Alternar() {
        bool ligar = Ligada() == null;
        await Agir(() => Servicos(ligar ? "iniciar" : "parar"), "bandeja.trabalhando");
    }

    async void DesligarESair() {
        if (await Agir(() => Servicos("parar"), "bandeja.trabalhando")) ExitThread();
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
        icone.Visible = false; icone.Dispose();
        base.ExitThreadCore();
    }
}
