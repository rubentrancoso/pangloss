// Casca do instalador: abre o pacote embutido em uma pasta temporária, roda o instalador e apaga a pasta no fim.
// Com argumentos (ex.: -Modelo qwen3.5:4b), instala sem janela e devolve o código de saída.
// -Lingua pt, en ou de escolhe a língua; sem isso, vale a do Windows.
// Com -Desinstalar -Pasta <pasta>, desinstala sem perguntar e guarda as configurações; com -Tudo, apaga tudo.
// A instalação deixa uma cópia deste programa na pasta dela. Aberto de lá, ele já aponta para aquela instalação.
using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Drawing;
using System.Windows.Forms;

[assembly: AssemblyTitle("Pangloss")]
[assembly: AssemblyProduct("Pangloss")]

static class Instalador {
    // Só para quando nem os textos do pacote puderam ser abertos.
    static void Avisar(Exception e) {
        string lingua = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName;
        if (lingua == "pt") MessageBox.Show("O instalador não conseguiu abrir. Confira se há espaço livre no disco e tente de novo.\n\n(" + e.GetType().Name + ")", "Pangloss");
        else if (lingua == "de") MessageBox.Show("Das Installationsprogramm konnte nicht geöffnet werden. Prüfen Sie, ob genug Speicherplatz frei ist, und versuchen Sie es erneut.\n\n(" + e.GetType().Name + ")", "Pangloss");
        else MessageBox.Show("The installer could not open. Check that there is free disk space and try again.\n\n(" + e.GetType().Name + ")", "Pangloss");
    }

    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int processo);

    // O Windows leva alguns segundos para abrir a janela de verdade, ainda mais com o antivírus olhando: isto aparece na hora.
    static Form Abertura() {
        string lingua = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName;
        var f = new Form { Text = "Pangloss", ClientSize = new Size(360, 92), FormBorderStyle = FormBorderStyle.FixedSingle, ControlBox = false, StartPosition = FormStartPosition.CenterScreen,
            BackColor = Color.White, Font = new Font("Segoe UI", 10), Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath) };
        f.Controls.Add(new Label { Text = lingua == "pt" ? "Abrindo o Pangloss..." : lingua == "de" ? "Pangloss wird geöffnet..." : "Opening Pangloss...", Location = new Point(20, 16), Size = new Size(320, 24) });
        f.Controls.Add(new ProgressBar { Location = new Point(20, 50), Size = new Size(320, 18), Style = ProgressBarStyle.Marquee });
        f.Show(); f.Activate(); Application.DoEvents();
        return f;
    }

    static string Aspas(string a) { return "'" + a.Replace("'", "''") + "'"; }

    [STAThread]
    static int Main(string[] args) {
        string pasta = Path.Combine(Path.GetTempPath(), "pangloss-" + Guid.NewGuid().ToString("N"));
        bool entregue = false;
        Form abertura = null;
        try {
            if (args.Length == 0 && Environment.GetEnvironmentVariable("PANGLOSS_SEM_ABERTURA") != "1") { Application.EnableVisualStyles(); abertura = Abertura(); }
            Directory.CreateDirectory(pasta);
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("app.zip"))
            using (var z = new ZipArchive(s)) z.ExtractToDirectory(pasta);
            // Vai junto com o pacote, para o instalar.ps1 deixar na pasta da instalação.
            string eu = Assembly.GetExecutingAssembly().Location, aqui = Path.GetDirectoryName(eu);
            File.Copy(eu, Path.Combine(pasta, "PanglossSetup.exe"));
            bool tirar = args.Contains("-Desinstalar", StringComparer.OrdinalIgnoreCase);
            if (tirar) args = args.Where(a => !a.Equals("-Desinstalar", StringComparison.OrdinalIgnoreCase)).Concat(new[] { "-SemPergunta" }).ToArray();
            string script = Path.Combine(pasta, tirar ? "desinstalar.ps1" : args.Length == 0 ? "janela-instalar.ps1" : "instalar.ps1");
            string linha = "-NoProfile -ExecutionPolicy Bypass -File \"" + script + "\" " +
                string.Join(" ", args.Select(a => a.Contains(" ") ? "\"" + a.TrimEnd('\\') + "\"" : a));
            // Programa aberto não pode ser apagado: com a janela, ele sai logo, e quem apaga a pasta temporária no fim é o PowerShell.
            // Assim, aberto de dentro da instalação, ele consegue desinstalar tudo, inclusive a si mesmo.
            bool janela = args.Length == 0;
            if (janela) linha = "-NoProfile -ExecutionPolicy Bypass -Command \"& " + Aspas(script) + "; Remove-Item -LiteralPath " + Aspas(pasta) + " -Recurse -Force\"";
            string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
            var inicio = new ProcessStartInfo(ps, linha) { UseShellExecute = false, CreateNoWindow = true };
            if (janela) {
                inicio.WorkingDirectory = Environment.SystemDirectory;   // não segurar a pasta que vai ser apagada
                if (File.Exists(Path.Combine(aqui, ".pangloss"))) {
                    inicio.EnvironmentVariables["PANGLOSS_PASTA"] = aqui;   // é esta que a janela mostra
                    // A cópia que mora na instalação só desinstala; para instalar existe o instalador.
                    if (Path.GetFileName(eu).Equals("uninstall.exe", StringComparison.OrdinalIgnoreCase)) inicio.EnvironmentVariables["PANGLOSS_SO_TIRAR"] = "1";
                }
            }
            string sinal = "Pangloss pronto " + Path.GetFileName(pasta);
            if (janela) inicio.EnvironmentVariables["PANGLOSS_PRONTO"] = sinal;
            using (var pronto = new EventWaitHandle(false, EventResetMode.ManualReset, sinal))
            using (var p = Process.Start(inicio)) {
                if (janela) {
                    entregue = true;
                    AllowSetForegroundWindow(-1);
                    // Só sai quando a janela aparecer (ou desistir): o ícone ao lado do relógio também espera por isto.
                    for (var t = Stopwatch.StartNew(); t.Elapsed.TotalSeconds < 120 && !pronto.WaitOne(30) && !p.HasExited; ) Application.DoEvents();
                    return 0;
                }
                p.WaitForExit();
                return p.ExitCode;
            }
        } catch (Exception e) {
            if (abertura != null) abertura.Close();
            if (args.Length == 0) Avisar(e);
            return 1;
        } finally {
            if (abertura != null) abertura.Dispose();
            if (!entregue) try { Directory.Delete(pasta, true); } catch { }
        }
    }
}
