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
using System.Management;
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
    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int processo);

    [STAThread]
    static int Main(string[] opcoes) {
        string raiz = Path.GetDirectoryName(Path.GetDirectoryName(Application.ExecutablePath));
        // O mesmo nome é montado em comum.ps1 (Stop-Bandeja).
        string nome = "Pangloss " + raiz.ToLowerInvariant().Replace('\\', '/');
        bool novo, soIcone = opcoes.Contains("--icone");   // sem isto (o atalho), é para abrir a conversa
        using (var unica = new Mutex(true, nome, out novo))
        using (var abrir = new EventWaitHandle(false, EventResetMode.AutoReset, nome + " abrir")) {
            if (!novo) {
                // Já há um aberto: é ele quem abre a conversa.
                if (!soIcone) { AllowSetForegroundWindow(-1); abrir.Set(); }
                return 0;
            }
            Environment.CurrentDirectory = Environment.SystemDirectory;   // não segurar a pasta da instalação
            SetProcessDPIAware();
            Application.EnableVisualStyles();
            using (var fechar = new EventWaitHandle(false, EventResetMode.AutoReset, nome + " fechar"))
            using (var conversa = new EventWaitHandle(false, EventResetMode.AutoReset, nome + " conversa"))
                Application.Run(new Bandeja(raiz, nome, fechar, abrir, conversa, !soIcone));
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

// A conversa abre em uma janela do navegador. Aqui ela ganha o nome e o ícone do Pangloss na barra de tarefas.
static class Janelas {
    delegate bool Cada(IntPtr janela, IntPtr nada);
    [DllImport("user32.dll")] static extern bool EnumWindows(Cada cada, IntPtr nada);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr janela);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr janela, out uint processo);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr janela, StringBuilder nome, int tamanho);
    [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr janela, ref Guid qual, out IPropertyStore loja);

    [StructLayout(LayoutKind.Sequential, Pack = 4)] struct Chave { public Guid Grupo; public int Numero; }
    [StructLayout(LayoutKind.Sequential)] struct Valor { public ushort Tipo; ushort a, b, c; public IntPtr Texto, Resto; }
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
        [PreserveSig] int GetCount(out int n);
        [PreserveSig] int GetAt(int i, out Chave c);
        [PreserveSig] int GetValue(ref Chave c, out Valor v);
        [PreserveSig] int SetValue(ref Chave c, ref Valor v);
        [PreserveSig] int Commit();
    }

    // As janelas de Edge ou Chrome abertas com o perfil desta instalação. As do dia a dia da pessoa ficam de fora.
    public static List<IntPtr> DaConversa(string perfil) {
        var donos = new HashSet<uint>();
        using (var busca = new ManagementObjectSearcher("SELECT ProcessId, CommandLine FROM Win32_Process WHERE Name='msedge.exe' OR Name='chrome.exe'"))
        using (var achados = busca.Get())
            foreach (ManagementObject p in achados)
                using (p) {
                    string linha = p["CommandLine"] as string;
                    if (linha != null && linha.IndexOf(perfil, StringComparison.OrdinalIgnoreCase) >= 0) donos.Add((uint)p["ProcessId"]);
                }
        var janelas = new List<IntPtr>();
        if (donos.Count > 0) EnumWindows((j, nada) => {
            uint dono;
            GetWindowThreadProcessId(j, out dono);
            var classe = new StringBuilder(64);
            if (donos.Contains(dono) && IsWindowVisible(j) && GetClassName(j, classe, 64) > 0 && classe.ToString() == "Chrome_WidgetWin_1") janelas.Add(j);
            return true;
        }, IntPtr.Zero);
        return janelas;
    }

    public static void Vestir(IntPtr janela, string nome, string programa, string icone) {
        var qual = typeof(IPropertyStore).GUID;
        IPropertyStore loja;
        if (SHGetPropertyStoreForWindow(janela, ref qual, out loja) != 0) return;
        // Comando, nome e ícone para quem fixar na barra; por último o identificador, que faz o Windows ler os outros.
        string[] textos = { "\"" + programa + "\"", nome, icone + ",0", "Pangloss.Conversa" };
        int[] numeros = { 2, 4, 3, 5 };
        for (int i = 0; i < textos.Length; i++) {
            var c = new Chave { Grupo = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Numero = numeros[i] };
            var v = new Valor { Tipo = 31, Texto = Marshal.StringToCoTaskMemUni(textos[i]) };
            loja.SetValue(ref c, ref v);
            Marshal.FreeCoTaskMem(v.Texto);
        }
        loja.Commit();
        Marshal.ReleaseComObject(loja);
    }
}

sealed class Bandeja : ApplicationContext {
    const string ChaveInicio = @"Software\Microsoft\Windows\CurrentVersion\Run";
    // Onde ficam as versões publicadas. É uma leitura pública: não manda nada sobre a pessoa nem sobre o computador.
    const string Versoes = "https://github.com/rubentrancoso/pangloss/releases/", BaixarDe = Versoes + "download/";
    // A página da última versão só encaminha para a página dela, e isso basta para saber o número. O endereço do arquivo e a soma dele vêm da consulta,
    // que o GitHub limita a 60 por hora para cada endereço de internet: numa empresa, todos os computadores dividem essas 60.
    const string PaginaDaUltima = Versoes + "latest", DadosDaUltima = "https://api.github.com/repos/rubentrancoso/pangloss/releases/latest";
    const string NomeInstalador = "PanglossSetup.exe";
    const string IdAvisos = "Pangloss";   // o mesmo das janelas, em comum.ps1; o desinstalar.ps1 apaga o registro dele
    const long MaiorInstalador = 200L * 1024 * 1024;
    [DllImport("user32.dll")] static extern bool DestroyIcon(IntPtr h);
    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int processo);

    sealed class Resultado { public int Codigo; public string Saida = "", Erro = ""; }
    sealed class Novidade { public Version Versao; public string Endereco, Sha256; public bool Falhou; }

    readonly string raiz, nome, dados;
    readonly Dictionary<string, object> textos;
    readonly string lingua;
    readonly NotifyIcon icone;
    readonly Icon verde, amarelo, vermelho, cinza;
    readonly ToolStripMenuItem estado, placa, conversa, funcoes, novidade, verificar, quando, otimizar, chave, inicio, sair;
    readonly System.Windows.Forms.Timer relogio, procura;
    readonly Version versao;
    readonly SynchronizationContext tela;
    object aviso;   // a notificação na tela: guardada para o clique continuar chegando
    Novidade nova;
    Version avisada;
    bool conferindo, agindo, estavaBem, balaoDaNova, perguntando, procurando, respondeu;
    int vez, falhas, semResposta;
    DateTime esperar = DateTime.MinValue, vista = DateTime.MinValue, proxima;   // vista e proxima: a última e a próxima procura de versão nova

    public Bandeja(string raiz, string nome, WaitHandle fechar, WaitHandle abrir, WaitHandle conversaAberta, bool abrirJa) {
        this.raiz = raiz; this.nome = nome; dados = Path.Combine(raiz, "dados");
        textos = Ler(Path.Combine(raiz, @"app\textos.json"));
        var config = Ler(Path.Combine(dados, "config.json"));
        object l = null;
        if (config != null) config.TryGetValue("idioma", out l);
        lingua = l as string ?? "en";
        object v = null, onde = null;
        var versoes = Ler(Path.Combine(raiz, @"app\versoes.json"));
        if (versoes != null) { versoes.TryGetValue("produto", out v); versoes.TryGetValue("comunidade", out onde); }
        string comunidade = onde as string ?? "";
        Version.TryParse(v as string, out versao);

        verde = Desenhar(Color.LimeGreen); amarelo = Desenhar(Color.Gold); vermelho = Desenhar(Color.Red); cinza = Desenhar(Color.DarkGray);
        var menu = new ContextMenuStrip();
        // O nome com a versão abre a página do que mudou nela.
        menu.Items.Add(versao == null ? new ToolStripMenuItem(T("produto")) { Enabled = false }
            : new ToolStripMenuItem(string.Format(T("bandeja.novidades"), T("produto") + " " + versao), null, delegate { AbrirPagina(Versoes + "tag/v" + versao); }));
        menu.Items.Add(estado = new ToolStripMenuItem(T("painel.conferindo")) { Enabled = false });
        menu.Items.Add(placa = new ToolStripMenuItem("") { Enabled = false, Visible = false });
        menu.Items.Add(novidade = new ToolStripMenuItem("", null, delegate { Atualizar(); }) { Visible = false });
        menu.Items.Add(verificar = new ToolStripMenuItem(T("bandeja.verificar"), null, delegate { Verificar(); }));
        menu.Items.Add(quando = new ToolStripMenuItem(T("bandeja.verificando")) { Enabled = false, Visible = versao != null });
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(conversa = new ToolStripMenuItem(T("painel.abrir"), null, delegate { Abrir(); }) { Font = new Font(menu.Font, FontStyle.Bold) });
        menu.Items.Add(funcoes = new ToolStripMenuItem(T("bandeja.funcoes"), null, async delegate { await Script("painel.ps1"); }));
        menu.Items.Add(new ToolStripMenuItem(T("bandeja.desempenho"), null, async delegate { await Script("desempenho.ps1"); }));
        menu.Items.Add(new ToolStripMenuItem(T("bandeja.diagnostico"), null, async delegate { await Script("diagnostico.ps1"); }) { ToolTipText = T("bandeja.diagnostico_quando") });
        menu.Items.Add(otimizar = new ToolStripMenuItem(T("bandeja.otimizar"), null, delegate { Otimizar(); }));
        menu.Items.Add(new ToolStripMenuItem(T("bandeja.comunidade"), null, delegate { AbrirPagina(comunidade); }) { Visible = comunidade.StartsWith("https://") });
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
            verificar.Enabled = !agindo && !procurando && versao != null;
            if (DateTime.Now - vista > TimeSpan.FromMinutes(1)) Procurar();   // quem abre o menu vê a resposta de agora
            DizerQuando();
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
        relogio.Tick += delegate { Conferir(); DizerQuando(); };
        relogio.Start();
        Conferir();
        // Procura versão nova logo ao abrir (inclusive depois de uma atualização), a cada conversa aberta, quando o menu abre, quando o computador acorda
        // e de 5 em 5 minutos.
        procura = new System.Windows.Forms.Timer();
        procura.Tick += delegate { Procurar(); };
        Agendar(3);
        SystemEvents.PowerModeChanged += (o, e) => { if (e.Mode == PowerModes.Resume) tela.Post(delegate { Agendar(10); }, null); };
        ThreadPool.RegisterWaitForSingleObject(abrir, delegate { tela.Post(delegate { Abrir(); }, null); }, null, -1, false);
        ThreadPool.RegisterWaitForSingleObject(conversaAberta, delegate { tela.Post(delegate { ConversaAberta(); }, null); }, null, -1, false);
        if (abrirJa) tela.Post(delegate { Abrir(); }, null);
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
                // A estrela fica no centro e mais cheia que a do ícone grande, para se ver bem pequena.
                float c = t * 0.5f, r = t * 0.42f, f = r * 0.26f;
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
        if (agindo) return;
        if (config == null || !config.ContainsKey("escolhido")) { await Agir(() => Script("abrir.ps1"), "bandeja.trabalhando"); return; }   // abre as funções, para escolher
        using (var j = new Andamento(T("produto"), Icon.ExtractAssociatedIcon(Application.ExecutablePath), T("produto"), T(Ligada() == null ? "painel.ligando" : "bandeja.abrindo"))) {
            j.Show(); j.Activate();
            AllowSetForegroundWindow(-1);   // se a conversa já estiver aberta, é o script que a traz para a frente
            await Agir(() => Script("abrir.ps1"), "bandeja.trabalhando");
        }
    }

    // Avisado por Open-Conversa (comum.ps1), venha a conversa do atalho, deste menu ou da janela das funções.
    async void ConversaAberta() {
        Agendar(3);
        string perfil = Path.Combine(raiz, @"dados\janela");
        var vestidas = new HashSet<IntPtr>();
        for (int i = 0; i < 20; i++) {   // o navegador leva alguns segundos para mostrar a janela
            await Task.Delay(i < 10 ? 500 : 2000);
            try {
                foreach (var j in await Task.Run(() => Janelas.DaConversa(perfil)))
                    if (vestidas.Add(j)) Janelas.Vestir(j, T("produto"), Application.ExecutablePath, Path.Combine(raiz, @"app\icone.ico"));
            } catch (Exception) { return; }   // é só aparência: a conversa funciona igual
            if (vestidas.Count > 0 && i >= 12) return;   // pode já haver uma aberta e outra a caminho
        }
    }

    // A linha do menu que diz se a placa de vídeo está em uso. Só é conferida quando o menu abre.
    async void OlharPlaca() {
        if (Ligada() == null) { placa.Visible = false; return; }
        var r = await Servicos("placa curta");
        placa.Text = r.Saida.Trim();
        placa.Visible = r.Codigo == 0 && placa.Text.Length > 0;
    }

    // No navegador da pessoa, onde ela já pode ter entrado na conta dela.
    void AbrirPagina(string endereco) {
        try { using (Process.Start(endereco)) { } } catch (Exception e) { Avisar(e.Message, ToolTipIcon.Warning); }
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

    // O número da última versão publicada, pela página dela, sem gastar a cota de consultas.
    static Version Ultima() {
        var pedido = Pedir(PaginaDaUltima);
        pedido.Method = "HEAD"; pedido.AllowAutoRedirect = false;
        using (var r = pedido.GetResponse()) {
            string vai = r.Headers["Location"] ?? "", antes = Versoes + "tag/v";
            if (!vai.StartsWith(antes)) throw new InvalidDataException();
            return Version.Parse(vai.Substring(antes.Length));
        }
    }

    // A última versão publicada, ou nada se não houver internet ou se a resposta não for a esperada.
    // Só faz a consulta limitada quando há o que baixar e ainda não se sabe de onde.
    static Novidade Buscar(Version atual, Novidade conhecida, bool interrompida) {
        try {
            var ultima = Ultima();
            if (ultima < atual || (ultima == atual && !interrompida)) return new Novidade { Versao = ultima };
            if (conhecida != null && conhecida.Versao == ultima && !conhecida.Falhou) return conhecida;
            Dictionary<string, object> d;
            using (var r = Pedir(DadosDaUltima).GetResponse())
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

    void Agendar(int segundos) {
        procura.Stop(); procura.Interval = segundos * 1000; procura.Start();
        proxima = DateTime.Now.AddSeconds(segundos);
    }

    // Diz no menu quando foi a última procura e quando será a próxima.
    void Procurou(bool resposta, int segundos) {
        vista = DateTime.Now; respondeu = resposta;
        Agendar(segundos);
        DizerQuando();
    }

    void DizerQuando() {
        if (procurando || vista == DateTime.MinValue) { quando.Text = T("bandeja.verificando"); return; }
        int faltam = Math.Max(1, (int)Math.Ceiling((proxima - DateTime.Now).TotalMinutes));
        quando.Text = string.Format(T(respondeu ? "bandeja.vista" : "bandeja.vista_falhou"), vista.ToShortTimeString(), faltam);
    }

    // O item do menu: a pessoa pediu, então sempre há uma resposta na tela.
    async void Verificar() {
        if (versao == null || agindo || procurando) return;
        verificar.Text = T("bandeja.verificando"); verificar.Enabled = false; procurando = true;
        Novidade n;
        try { n = await BuscarAgora(); }
        finally { verificar.Text = T("bandeja.verificar"); verificar.Enabled = true; procurando = false; }
        Procurou(n != null, n == null ? 60 : 5 * 60);
        if (n != null && Guardar(n)) { avisada = n.Versao; Atualizar(); return; }   // ele mesmo pergunta antes de atualizar
        using (var frente = new Form { TopMost = true })
            MessageBox.Show(frente, n == null ? T("bandeja.sem_resposta") : string.Format(T("bandeja.em_dia"), versao), T("produto"), MessageBoxButtons.OK, n == null ? MessageBoxIcon.Warning : MessageBoxIcon.Information);
    }

    // Uma atualização que foi interrompida (faltou luz, por exemplo) é oferecida de novo.
    bool Interrompida { get { return File.Exists(Path.Combine(raiz, @"antes\em-andamento")); } }

    Task<Novidade> BuscarAgora() {
        var conhecida = nova; bool interrompida = Interrompida;
        return Task.Run(() => Buscar(versao, conhecida, interrompida));
    }

    // Põe a versão nova no menu, ou tira o que havia lá. Verdadeiro se há o que atualizar.
    bool Guardar(Novidade n) {
        if (n.Endereco == null || n.Versao < versao || (n.Versao == versao && !Interrompida)) { nova = null; novidade.Visible = false; verificar.Visible = true; TirarNotificacao(); return false; }
        nova = n;
        novidade.Text = string.Format(T("bandeja.atualizar"), n.Versao);
        novidade.Visible = true; verificar.Visible = false;   // um no lugar do outro: com o menu aberto, nada muda de lugar sob o mouse
        return true;
    }

    async void Procurar() {
        if (versao == null || agindo || procurando) return;
        procurando = true; verificar.Enabled = false; DizerQuando();
        Novidade n;
        try { n = await BuscarAgora(); } finally { procurando = false; verificar.Enabled = !agindo; }
        semResposta = n == null ? semResposta + 1 : 0;
        Procurou(n != null, n == null && semResposta < 5 ? 60 : 5 * 60);   // ainda sem internet: tenta de novo em um minuto
        if (n == null || !Guardar(n)) return;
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
            if (!await Agir(() => Task.Run(() => Baixar(n, j.Passo)), "bandeja.baixando")) {
                n.Falhou = true;   // a próxima procura pergunta de novo de onde baixar
                MessageBox.Show(j.IsDisposed ? null : j, T("bandeja.nao_baixou"), T("produto"), MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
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
            if (sim) k.SetValue(nome, "\"" + Application.ExecutablePath + "\" --icone"); else k.DeleteValue(nome, false);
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
