<#
Organizador de Ícones: separa os ícones da área de trabalho em seções, com os títulos desenhados no papel de parede.

  Clique com o botão direito neste arquivo -> "Executar com o PowerShell" para abrir o programa.
  Na primeira vez ele cria na área de trabalho o atalho "Organizador de Ícones".

  organizar-icones.ps1             abre a janela do programa
  organizar-icones.ps1 -Arrumar    só arruma, sem abrir janela
  organizar-icones.ps1 -Esperar    arruma depois que a área de trabalho carregar (usado ao iniciar o Windows)
  organizar-icones.ps1 -Vigiar     fica de olho na área de trabalho e arruma cada ícone novo na hora

As seções ficam em perfis\<nome>.txt, um perfil por arquivo; telas.txt diz qual perfil vale em cada tela. O que acontece fica em organizar-icones.log.
Projeto: https://github.com/marinsgabriel1997/organizar-icones
#>
param(
    [switch]$Arrumar,
    [switch]$Esperar,
    [switch]$Vigiar
)
$ErrorActionPreference = 'Stop'
$pasta = $PSScriptRoot
$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

# O script usa o Windows PowerShell 5.1, que vem em todo Windows 10 e 11.
# Se foi aberto no PowerShell 7, chama o 5.1 com os mesmos parâmetros.
if ($PSVersionTable.PSEdition -eq 'Core') {
    $argumentos = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath)
    foreach ($p in $PSBoundParameters.Keys) { $argumentos += "-$p" }
    & $powershell @argumentos
    exit $LASTEXITCODE
}

# Código que conversa com o Explorer (interfaces COM IFolderView) e desenha o papel de parede.
# O PowerShell não consegue chamar essas interfaces sozinho, por isso o trecho em C# é carregado com Add-Type.
$codigo = @'
using System.Collections.Generic;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using System;

namespace OrganizarIcones
{
// Conversa com o Explorer pela API documentada IFolderView (lê e move os ícones da área de trabalho).
// Mesma rota do exemplo de Raymond Chen: https://devblogs.microsoft.com/oldnewthing/20130318-00/?p=4933


[StructLayout(LayoutKind.Sequential)]
public struct PONTO { public int x; public int y; }

[ComImport, Guid("85CB6900-4D95-11CF-960C-0080C7F4EE85"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
public interface IShellWindows
{
    int Count { get; }
    [return: MarshalAs(UnmanagedType.IDispatch)] object Item([In, Optional] object index);
    [return: MarshalAs(UnmanagedType.IUnknown)] object _NewEnum();
    int Register([MarshalAs(UnmanagedType.IDispatch)] object pid, int hwnd, int swClass);
    int RegisterPending(int threadId, [In] ref object loc, [In] ref object locRoot, int swClass);
    void Revoke(int cookie);
    void OnNavigate(int cookie, [In] ref object loc);
    void OnActivated(int cookie, bool active);
    [return: MarshalAs(UnmanagedType.IDispatch)]
    object FindWindowSW([In] ref object loc, [In] ref object locRoot, int swClass, out int hwnd, int options);
}

[ComImport, Guid("6D5140C1-7436-11CE-8034-00AA006009FA"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IServiceProvider_
{
    [PreserveSig] int QueryService(ref Guid sid, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object obj);
}

[ComImport, Guid("000214E2-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IShellBrowser
{
    void GetWindow(out IntPtr hwnd);
    void ContextSensitiveHelp(int enter);
    void InsertMenusSB(IntPtr a, IntPtr b);
    void SetMenuSB(IntPtr a, IntPtr b, IntPtr c);
    void RemoveMenusSB(IntPtr a);
    void SetStatusTextSB(IntPtr a);
    void EnableModelessSB(int a);
    void TranslateAcceleratorSB(IntPtr a, short b);
    void BrowseObject(IntPtr a, uint b);
    void GetViewStateStream(uint a, out IntPtr b);
    void GetControlWindow(uint a, out IntPtr b);
    void SendControlMsg(uint a, uint b, IntPtr c, IntPtr d, out IntPtr e);
    void QueryActiveShellView([MarshalAs(UnmanagedType.IUnknown)] out object view);
}

[ComImport, Guid("1AF3A467-214F-4298-908E-06B03E0B39F9"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IFolderView2
{
    // IFolderView
    void GetCurrentViewMode(out uint mode);
    void SetCurrentViewMode(uint mode);
    void GetFolder(ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object folder);
    void Item(int index, out IntPtr pidl);
    void ItemCount(uint flags, out int count);
    void Items(uint flags, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object items);
    void GetSelectionMarkedItem(out int item);
    void GetFocusedItem(out int item);
    void GetItemPosition(IntPtr pidl, out PONTO pt);
    void GetSpacing(ref PONTO pt);
    void GetDefaultSpacing(out PONTO pt);
    [PreserveSig] int GetAutoArrange();
    void SelectItem(int item, uint flags);
    void SelectAndPositionItems(uint cidl, [In, MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 0)] IntPtr[] apidl, [In, MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 0)] PONTO[] apt, uint flags);
    // IFolderView2
    void SetGroupBy(IntPtr key, int ascending);
    void GetGroupBy(IntPtr key, out int ascending);
    void SetViewProperty(IntPtr pidl, IntPtr key, IntPtr var);
    void GetViewProperty(IntPtr pidl, IntPtr key, IntPtr var);
    void SetTileViewProperties(IntPtr pidl, [MarshalAs(UnmanagedType.LPWStr)] string props);
    void SetExtendedTileViewProperties(IntPtr pidl, [MarshalAs(UnmanagedType.LPWStr)] string props);
    void SetText(int type, [MarshalAs(UnmanagedType.LPWStr)] string text);
    void SetCurrentFolderFlags(uint mask, uint flags);
    void GetCurrentFolderFlags(out uint flags);
}

[ComImport, Guid("000214E6-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IShellFolder
{
    void ParseDisplayName(IntPtr hwnd, IntPtr bc, [MarshalAs(UnmanagedType.LPWStr)] string name, IntPtr eaten, out IntPtr pidl, IntPtr attr);
    void EnumObjects(IntPtr hwnd, uint flags, out IntPtr e);
    void BindToObject(IntPtr pidl, IntPtr bc, ref Guid iid, out IntPtr obj);
    void BindToStorage(IntPtr pidl, IntPtr bc, ref Guid iid, out IntPtr obj);
    [PreserveSig] int CompareIDs(IntPtr lParam, IntPtr a, IntPtr b);
    void CreateViewObject(IntPtr hwnd, ref Guid iid, out IntPtr obj);
    void GetAttributesOf(uint cidl, IntPtr apidl, ref uint attr);
    void GetUIObjectOf(IntPtr hwnd, uint cidl, IntPtr apidl, ref Guid iid, IntPtr r, out IntPtr obj);
    void GetDisplayNameOf(IntPtr pidl, uint flags, IntPtr strret);
    void SetNameOf(IntPtr hwnd, IntPtr pidl, [MarshalAs(UnmanagedType.LPWStr)] string name, uint flags, out IntPtr pidlOut);
}

public static class Programa
{
    const int SWC_DESKTOP = 8;
    const int SWFO_NEEDDISPATCH = 1;
    const uint SVSI_POSITIONITEM = 0x80;
    const uint FWF_AUTOARRANGE = 0x1;
    const uint SHGDN_INFOLDER_FORPARSING = 0x8001;

    public static string Pasta = AppDomain.CurrentDomain.BaseDirectory;
    static string arquivoDeLog { get { return Path.Combine(Pasta, "organizar-icones.log"); } }

    [DllImport("shlwapi.dll", CharSet = CharSet.Unicode)]
    static extern int StrRetToBSTR(IntPtr strret, IntPtr pidl, [MarshalAs(UnmanagedType.BStr)] out string texto);

    [DllImport("user32.dll")]
    static extern int GetSystemMetrics(int indice);

    public static void Log(string texto)
    {
        string linha = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "  " + texto;
        try { Console.WriteLine(texto); } catch { }
        try { File.AppendAllText(arquivoDeLog, linha + Environment.NewLine, Encoding.UTF8); } catch { }
    }

    public static IFolderView2 EsperarAreaDeTrabalho(bool esperar)
    {
        int tentativas = esperar ? 120 : 1;
        for (int t = 0; t < tentativas; t++)
        {
            try
            {
                var v = PegarVisaoDaAreaDeTrabalho();
                int n; v.ItemCount(2, out n);
                if (n > 0) { if (esperar) Thread.Sleep(5000); return v; }
            }
            catch (Exception e) { if (t == tentativas - 1) throw; if (t == 0) Log("Aguardando a área de trabalho: " + e.Message); }
            Thread.Sleep(1000);
        }
        throw new Exception("Área de trabalho não ficou pronta.");
    }

    public static IFolderView2 PegarVisaoDaAreaDeTrabalho()
    {
        Type tipo = Type.GetTypeFromCLSID(new Guid("9BA05972-F6A8-11CF-A442-00A0C90A8F39"));
        IShellWindows janelas = (IShellWindows)Activator.CreateInstance(tipo);
        object loc = 0;          // CSIDL_DESKTOP
        object locRoot = null;
        int hwnd;
        object disp = janelas.FindWindowSW(ref loc, ref locRoot, SWC_DESKTOP, out hwnd, SWFO_NEEDDISPATCH);
        if (disp == null) throw new Exception("Área de trabalho não encontrada (Explorer ainda carregando?)");

        Guid sidTopLevelBrowser = new Guid("4C96BE40-915C-11CF-99D3-00AA004AE837");
        Guid iidShellBrowser = typeof(IShellBrowser).GUID;
        object obj;
        int hr = ((IServiceProvider_)disp).QueryService(ref sidTopLevelBrowser, ref iidShellBrowser, out obj);
        if (hr != 0) Marshal.ThrowExceptionForHR(hr);
        object visao;
        ((IShellBrowser)obj).QueryActiveShellView(out visao);
        return (IFolderView2)visao;
    }

    public struct Icone { public string Nome; public int X; public int Y; public IntPtr Pidl; }

    public static List<Icone> LerIcones(IFolderView2 visao)
    {
        Guid iidShellFolder = typeof(IShellFolder).GUID;
        object pastaObj;
        visao.GetFolder(ref iidShellFolder, out pastaObj);
        IShellFolder pasta = (IShellFolder)pastaObj;

        int total;
        visao.ItemCount(2 /* SVGIO_ALLVIEW */, out total);
        var lista = new List<Icone>();
        IntPtr strret = Marshal.AllocCoTaskMem(1024);
        try
        {
            for (int i = 0; i < total; i++)
            {
                IntPtr pidl;
                visao.Item(i, out pidl);
                PONTO pt;
                visao.GetItemPosition(pidl, out pt);
                pasta.GetDisplayNameOf(pidl, SHGDN_INFOLDER_FORPARSING, strret);
                string nome;
                StrRetToBSTR(strret, pidl, out nome);
                lista.Add(new Icone { Nome = nome, X = pt.x, Y = pt.y, Pidl = pidl });
            }
        }
        finally { Marshal.FreeCoTaskMem(strret); }
        return lista;
    }

    public static void LiberarPidls(List<Icone> lista)
    {
        foreach (var i in lista) Marshal.FreeCoTaskMem(i.Pidl);
    }

    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool SystemParametersInfo(uint acao, uint param, StringBuilder texto, uint ini);
    [DllImport("user32.dll")]
    static extern bool SystemParametersInfo(uint acao, uint param, ref RETANGULO ret, uint ini);
    [StructLayout(LayoutKind.Sequential)] public struct RETANGULO { public int esq, topo, dir, baixo; }

    // Troca o papel de parede (0x14 = SPI_SETDESKWALLPAPER; 3 = gravar no perfil e avisar o sistema)
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool SystemParametersInfo(uint acao, uint param, string texto, uint ini);
    public static bool TrocarPapel(string imagem) { return SystemParametersInfo(0x14, 0, imagem, 3); }

    // Faz as janelas do configurador usarem pixels reais da tela, iguais às posições dos ícones.
    public static void AtivarDpi() { SetProcessDPIAware(); }

    // Nome e posição (em pixels) de cada ícone da área de trabalho, para o configurador.
    public class IconeNaTela { public string Nome; public int X; public int Y; }
    public static List<IconeNaTela> IconesNaTela()
    {
        var visao = PegarVisaoDaAreaDeTrabalho();
        var lista = LerIcones(visao);
        var r = new List<IconeNaTela>();
        foreach (var i in lista) r.Add(new IconeNaTela { Nome = i.Nome, X = i.X, Y = i.Y });
        LiberarPidls(lista);
        return r;
    }


    // ---------------- Ações da janela principal ----------------

    public static string Script;   // caminho do organizar-icones.ps1 (para os atalhos)
    static string PowerShellExe { get { return Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"); } }
    static string AtalhoInicio { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Startup), "Organizador de Icones.lnk"); } }
    static string AtalhoVigia { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Startup), "Organizador de Icones - arrumar icones novos.lnk"); } }
    static string Desktop { get { return Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory); } }

    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr hwnd, int modo);
    public static void EsconderConsole() { var h = GetConsoleWindow(); if (h != IntPtr.Zero) ShowWindow(h, 0); }

    // Cria um atalho .lnk que roda o script com os parâmetros dados, sem mostrar janela.
    public static void CriarAtalho(string caminho, string parametros, string descricao, string icone)
    {
        object ws = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        object lnk = ws.GetType().InvokeMember("CreateShortcut", System.Reflection.BindingFlags.InvokeMethod, null, ws, new object[] { caminho });
        Action<string, object> por = (nome, valor) => lnk.GetType().InvokeMember(nome, System.Reflection.BindingFlags.SetProperty, null, lnk, new[] { valor });
        por("TargetPath", PowerShellExe);
        por("Arguments", ("-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + Script + "\" " + parametros).Trim());
        por("WorkingDirectory", Path.GetDirectoryName(Script));
        por("Description", descricao);
        por("IconLocation", icone);
        por("WindowStyle", 7);
        lnk.GetType().InvokeMember("Save", System.Reflection.BindingFlags.InvokeMethod, null, lnk, null);
    }

    // Na primeira vez: guarda o papel de parede e a posição dos ícones, para "Voltar como era antes";
    // cria o atalho do programa na área de trabalho e o secoes.txt a partir do exemplo.
    public static void PrepararPrimeiroUso(string pasta)
    {
        Pasta = pasta;
        string papel = Path.Combine(pasta, "papel-de-parede-original.jpg");
        string atual = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), @"Microsoft\Windows\Themes\TranscodedWallpaper");
        if (!File.Exists(papel) && File.Exists(atual)) File.Copy(atual, papel);

        string posicoes = Path.Combine(pasta, "posicoes-antes-do-primeiro-uso.txt");
        if (!File.Exists(posicoes))
        {
            var sb = new StringBuilder("# x<TAB>y<TAB>nome: onde cada ícone estava antes do primeiro uso\r\n");
            foreach (var i in IconesNaTela()) sb.Append(i.X + "\t" + i.Y + "\t" + i.Nome + "\r\n");
            File.WriteAllText(posicoes, sb.ToString(), new UTF8Encoding(false));
        }

        Perfis.Migrar(pasta);

        string atalhoPrograma = Path.Combine(Desktop, "Organizador de Ícones.lnk");
        if (Script != null && !File.Exists(atalhoPrograma))
            CriarAtalho(atalhoPrograma, "", "Abre o Organizador de Ícones", Path.Combine(Environment.SystemDirectory, "imageres.dll") + ",174");
        // atalhos de versões anteriores: só fica o atalho que abre o programa
        foreach (var antigo in new[] { "Mostrar grade.lnk", "Arrumar área de trabalho.lnk", "Organizar ícones.lnk" })
        {
            string a = Path.Combine(Desktop, antigo);
            if (File.Exists(a)) File.Delete(a);
        }
        // atalhos da pasta Inicializar com o nome antigo: recria com o nome novo
        string inicializar = Environment.GetFolderPath(Environment.SpecialFolder.Startup);
        string inicioAntigo = Path.Combine(inicializar, "Organizar icones da area de trabalho.lnk");
        if (File.Exists(inicioAntigo)) { File.Delete(inicioAntigo); if (Script != null) LigarInicio(true); }
        string vigiaAntiga = Path.Combine(inicializar, "Organizar icones - arrumar icones novos.lnk");
        if (File.Exists(vigiaAntiga) && Script != null)
        {
            File.Delete(vigiaAntiga);
            CriarAtalho(AtalhoVigia, "-Vigiar", "Arruma na hora cada ícone novo da área de trabalho", Path.Combine(Environment.SystemDirectory, "imageres.dll") + ",174");
        }
    }

    public static string ArrumarAgora(string pasta)
    {
        Pasta = pasta;
        string secoes = Perfis.ArquivoAtual(pasta);
        if (secoes == null) return "Esta tela (" + Perfis.Tela() + ") ainda não tem perfil. Escolha um perfil acima ou clique em \"Editar seções\".";
        Secoes.Aplicar(secoes, false, true);
        if (Secoes.UltimoNaoCabe != null) return "Não arrumei: " + Secoes.UltimoNaoCabe + " Escolha outro perfil para esta tela.";
        return "Pronto: " + Secoes.UltimoTotal + " ícones arrumados em " + Secoes.UltimasSecoes + " seções."
            + (Secoes.UltimosSemLugar > 0 ? " " + Secoes.UltimosSemLugar + " ficaram fora (veja o organizar-icones.log)." : "");
    }

    public static string GravarPosicoes(string pasta) { Pasta = pasta; return Secoes.GravarPosicoes(Perfis.ArquivoAtual(pasta)); }

    public static bool InicioLigado() { return File.Exists(AtalhoInicio); }

    public static string LigarInicio(bool ligar)
    {
        if (ligar)
        {
            CriarAtalho(AtalhoInicio, "-Esperar", "Organiza os ícones da área de trabalho a cada login", Path.Combine(Environment.SystemDirectory, "imageres.dll") + ",174");
            return "Ligado: a cada login, os ícones voltam para as suas seções.";
        }
        if (File.Exists(AtalhoInicio)) File.Delete(AtalhoInicio);
        return "Desligado: o Windows não arruma mais os ícones ao iniciar.";
    }

    // ---------------- Arrumar ícones novos sozinho ----------------
    // Um PowerShell sem janela fica de olho nas pastas da área de trabalho (a sua e a pública).
    // Quando aparece um atalho ou arquivo novo, espera 2 segundos sem novidade e arruma.

    public static bool VigiaLigada() { return File.Exists(AtalhoVigia); }

    public static string LigarVigia(bool ligar)
    {
        if (ligar)
        {
            CriarAtalho(AtalhoVigia, "-Vigiar", "Arruma na hora cada ícone novo da área de trabalho", Path.Combine(Environment.SystemDirectory, "imageres.dll") + ",174");
            PararVigia();
            var info = new System.Diagnostics.ProcessStartInfo(PowerShellExe,
                "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + Script + "\" -Vigiar")
                { CreateNoWindow = true, UseShellExecute = false, WorkingDirectory = Path.GetDirectoryName(Script) };
            System.Diagnostics.Process.Start(info);
            return "Ligado: atalho novo na área de trabalho vai na hora para a sua seção.";
        }
        if (File.Exists(AtalhoVigia)) File.Delete(AtalhoVigia);
        PararVigia();
        return "Desligado: ícones novos só são arrumados ao clicar em \"Arrumar agora\" ou no login.";
    }

    static string ArquivoPid { get { return Path.Combine(Pasta, "vigia.pid"); } }

    static void PararVigia()
    {
        try
        {
            if (!File.Exists(ArquivoPid)) return;
            int pid = int.Parse(File.ReadAllText(ArquivoPid).Trim());
            var p = System.Diagnostics.Process.GetProcessById(pid);
            if (p.ProcessName.Equals("powershell", StringComparison.OrdinalIgnoreCase)) { p.Kill(); p.WaitForExit(3000); }
        }
        catch { }
        try { File.Delete(ArquivoPid); } catch { }
    }

    static Mutex mutexVigia;

    static void Vigiar(string pasta)
    {
        bool primeiro;
        mutexVigia = new Mutex(true, "OrganizarIcones.Vigia", out primeiro);
        if (!primeiro) { Log("Vigia: já havia outra rodando; esta saiu."); return; }
        File.WriteAllText(ArquivoPid, System.Diagnostics.Process.GetCurrentProcess().Id.ToString());
        EsperarAreaDeTrabalho(true);

        object trava = new object();
        bool pendente = false; DateTime ultimo = DateTime.MinValue;
        var vigias = new List<FileSystemWatcher>();
        foreach (var dir in new[] { Desktop, Environment.GetFolderPath(Environment.SpecialFolder.CommonDesktopDirectory) })
        {
            if (string.IsNullOrEmpty(dir) || !Directory.Exists(dir)) continue;
            var w = new FileSystemWatcher(dir) { NotifyFilter = NotifyFilters.FileName | NotifyFilters.DirectoryName, IncludeSubdirectories = false };
            FileSystemEventHandler marcar = (s, e) => { lock (trava) { pendente = true; ultimo = DateTime.Now; } };
            w.Created += marcar;
            w.Renamed += (s, e) => marcar(s, e);
            w.EnableRaisingEvents = true;
            vigias.Add(w);
        }
        Log("Vigia ligada: arruma na hora os ícones novos da área de trabalho.");
        while (true)
        {
            Thread.Sleep(1000);
            bool agora = false;
            lock (trava) { if (pendente && (DateTime.Now - ultimo).TotalSeconds >= 2) { pendente = false; agora = true; } }
            if (!agora) continue;
            string secoes = Perfis.ArquivoAtual(pasta);
            if (secoes == null) continue;
            try
            {
                Secoes.Aplicar(secoes, false, false);
                Log("Arrumado na hora: apareceu ícone novo (" + Secoes.UltimoTotal + " ícones).");
            }
            catch (Exception e) { Log("ERRO na vigia: " + e.Message); }
        }
    }

    public static string VoltarComoEra(string pasta)
    {
        Pasta = pasta;
        LigarInicio(false);
        LigarVigia(false);
        string papel = Path.Combine(pasta, "papel-de-parede-original.jpg");
        if (File.Exists(papel)) TrocarPapel(papel);
        string posicoes = Path.Combine(pasta, "posicoes-antes-do-primeiro-uso.txt");
        if (!File.Exists(posicoes)) return "Papel de parede original de volta. Não há posições antigas guardadas.";

        var desejado = new Dictionary<string, PONTO>(StringComparer.OrdinalIgnoreCase);
        foreach (string linha in File.ReadAllLines(posicoes, Encoding.UTF8))
        {
            if (linha.StartsWith("#")) continue;
            var p = linha.Split(new[] { '\t' }, 3);
            if (p.Length == 3) desejado[p[2]] = new PONTO { x = int.Parse(p[0]), y = int.Parse(p[1]) };
        }
        var visao = PegarVisaoDaAreaDeTrabalho();
        var lista = LerIcones(visao);
        var pidls = new List<IntPtr>(); var pontos = new List<PONTO>();
        foreach (var i in lista) { PONTO alvo; if (desejado.TryGetValue(i.Nome, out alvo)) { pidls.Add(i.Pidl); pontos.Add(alvo); } }
        for (int passo = 0; passo < 2; passo++)
        {
            if (pidls.Count > 0) visao.SelectAndPositionItems((uint)pidls.Count, pidls.ToArray(), pontos.ToArray(), SVSI_POSITIONITEM);
            Thread.Sleep(100);
        }
        LiberarPidls(lista);
        Log("Voltou como era antes: " + pidls.Count + " ícones e papel de parede original.");
        return "Pronto: " + pidls.Count + " ícones no lugar de antes, papel de parede original e arranjo automático desligado.";
    }

    public static string Resumo(string pasta)
    {
        string perfil = Perfis.PerfilDaTela(pasta);
        if (perfil == null) return "Esta tela ainda não tem perfil. Escolha um acima ou comece por \"Editar seções\".";
        string papel;
        int n = Secoes.LerConfig(Perfis.Arquivo(pasta, perfil), out papel).Count;
        return "Perfil " + perfil + ": " + n + " seções." + (InicioLigado() ? " Arruma sozinho a cada login." : "") + (VigiaLigada() ? " Ícones novos vão na hora para a seção." : "");
    }

    // Ponto de entrada chamado pelo organizar-icones.ps1.
    // comando: "arrumar" (aplica as seções) ou "grade" (mostra a grade numerada)
    public static int Executar(string pasta, string comando, bool esperar)
    {
        Pasta = pasta;
        int resultado = 0;
        ThreadStart corpo = () =>
        {
            try
            {
                SetProcessDPIAware();
                if (comando == "vigiar") { Vigiar(pasta); return; }
                try { Perfis.Migrar(pasta); } catch (Exception e) { Log("ERRO ao criar os perfis: " + e.Message); }
                string secoes = Perfis.ArquivoAtual(pasta);
                if (secoes == null) { Log("A tela " + Perfis.Tela() + " não tem perfil; não mexi nos ícones."); return; }
                resultado = Secoes.Aplicar(secoes, esperar, true, comando == "grade");
            }
            catch (Exception e) { Log("ERRO: " + e.Message); resultado = 2; }
        };
        // a API do Explorer precisa de uma thread STA
        if (Thread.CurrentThread.GetApartmentState() == ApartmentState.STA) corpo();
        else { var th = new Thread(corpo); th.SetApartmentState(ApartmentState.STA); th.Start(); th.Join(); }
        return resultado;
    }
}

// Perfis: cada perfil é um conjunto de seções (perfis\<nome>.txt). Cada tela (resolução + escala)
// tem um perfil ligado a ela em telas.txt. Um perfil cabe numa tela quando a grade da tela tem
// colunas e linhas suficientes para todas as seções: um perfil menor cabe numa tela maior.
public static class Perfis
{
    public static string Pasta(string raiz) { return Path.Combine(raiz, "perfis"); }
    public static string Arquivo(string raiz, string nome) { return Path.Combine(Pasta(raiz), nome + ".txt"); }
    static string ArquivoTelas(string raiz) { return Path.Combine(raiz, "telas.txt"); }

    // A tela de agora, como texto: "3840x2160 125%"
    public static string Tela()
    {
        var b = Screen.PrimaryScreen.Bounds;
        int escala;
        using (var g = Graphics.FromHwnd(IntPtr.Zero)) escala = (int)Math.Round(g.DpiX * 100 / 96);
        return b.Width + "x" + b.Height + " " + escala + "%";
    }
    // Para o "feito em" de um perfil novo: "3840x2160 125%, grade 40x17"
    public static string FeitoEmAgora()
    {
        var g = Secoes.MedirGrade();
        return Tela() + ", grade " + g.Colunas + "x" + g.Linhas;
    }

    public static List<string> Nomes(string raiz)
    {
        if (!Directory.Exists(Pasta(raiz))) return new List<string>();
        return Directory.GetFiles(Pasta(raiz), "*.txt").Select(f => Path.GetFileNameWithoutExtension(f))
            .OrderBy(n => n, StringComparer.CurrentCultureIgnoreCase).ToList();
    }

    public static Dictionary<string, string> LerTelas(string raiz)
    {
        var d = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        if (!File.Exists(ArquivoTelas(raiz))) return d;
        foreach (string l in File.ReadAllLines(ArquivoTelas(raiz), Encoding.UTF8))
        {
            if (l.TrimStart().StartsWith("#")) continue;
            int i = l.IndexOf('=');
            if (i > 0) d[l.Substring(0, i).Trim()] = l.Substring(i + 1).Trim();
        }
        return d;
    }

    public static void LigarTela(string raiz, string tela, string perfil)
    {
        var d = LerTelas(raiz);
        d[tela] = perfil;
        var sb = new StringBuilder("# Qual perfil vale em cada tela (resolução e escala). O programa escolhe sozinho pela tela de agora.\r\n");
        foreach (var kv in d) sb.Append(kv.Key + " = " + kv.Value + "\r\n");
        File.WriteAllText(ArquivoTelas(raiz), sb.ToString(), new UTF8Encoding(false));
    }

    public static string PerfilDaTela(string raiz)
    {
        string nome;
        if (!LerTelas(raiz).TryGetValue(Tela(), out nome)) return null;
        return File.Exists(Arquivo(raiz, nome)) ? nome : null;
    }

    public static string ArquivoAtual(string raiz)
    {
        string nome = PerfilDaTela(raiz);
        return nome == null ? null : Arquivo(raiz, nome);
    }

    // Tamanho que o perfil ocupa, em células: { colunas, linhas }
    public static int[] Tamanho(List<Secoes.Secao> secoes)
    {
        int c = 0, l = 0;
        foreach (var s in secoes) { c = Math.Max(c, s.Col + s.Larg); l = Math.Max(l, s.Lin + s.Alt); }
        return new[] { c, l };
    }

    // null se cabe; senão, o motivo em palavras
    public static string NaoCabe(List<Secoes.Secao> secoes, int colunas, int linhas)
    {
        var t = Tamanho(secoes);
        if (t[0] <= colunas && t[1] <= linhas) return null;
        return "o perfil precisa de " + t[0] + " colunas e " + t[1] + " linhas, e esta tela tem " + colunas + " x " + linhas + ".";
    }

    // Primeira vez com perfis: o secoes.txt antigo (ou o exemplo) vira o perfil "Principal", ligado à tela de agora.
    public static void Migrar(string raiz)
    {
        Directory.CreateDirectory(Pasta(raiz));
        if (Nomes(raiz).Count > 0) return;
        string antigo = Path.Combine(raiz, "secoes.txt"), exemplo = Path.Combine(raiz, "secoes.exemplo.txt");
        string principal = Arquivo(raiz, "Principal");
        string origem = File.Exists(antigo) ? antigo : (File.Exists(exemplo) ? exemplo : null);
        if (origem == null) return;
        string papel;
        var secoes = Secoes.LerConfig(origem, out papel);
        Secoes.GravarConfig(principal, papel, secoes, FeitoEmAgora());
        if (origem == antigo) File.Move(antigo, antigo + ".antigo");
        LigarTela(raiz, Tela(), "Principal");
        Programa.Log("Perfis: " + Path.GetFileName(origem) + " virou o perfil Principal, ligado à tela " + Tela() + ".");
    }

    // Cria um perfil vazio (ou cópia de outro) e liga à tela de agora.
    public static string Criar(string raiz, string nome, string copiarDe)
    {
        foreach (char c in Path.GetInvalidFileNameChars()) if (nome.IndexOf(c) >= 0) throw new Exception("o nome não pode ter " + c);
        string arq = Arquivo(raiz, nome);
        if (File.Exists(arq)) throw new Exception("já existe um perfil chamado " + nome);
        Directory.CreateDirectory(Pasta(raiz));
        string papel = "papel-de-parede-original.jpg";
        var secoes = copiarDe != null ? Secoes.LerConfig(Arquivo(raiz, copiarDe), out papel) : new List<Secoes.Secao>();
        Secoes.GravarConfig(arq, papel, secoes, FeitoEmAgora());
        LigarTela(raiz, Tela(), nome);
        return arq;
    }
}

// Seções da área de trabalho: cada ícone vai para a seção cuja regra casa com o nome dele,
// e o papel de parede ganha um painel com o título de cada seção.
//
// Formato do secoes.txt:
//   papel = C:\caminho\da\imagem.jpg        (imagem de fundo; opcional)
//   [Nome da seção]
//   largura = 5      quantos ícones lado a lado (tamanho da seção)
//   altura = 2       quantas fileiras de ícones (o título fica em cima, à parte)
//   coluna = 1       coluna da tela onde a seção começa (grade numerada a partir de 1)
//   linha = 1        linha da tela onde fica o título da seção
//   regra = Steam.lnk                       (nome exato ou com * e ?; uma por linha)
// Nome exato ganha de curinga. Entre curingas, vale a primeira seção do arquivo; "*" sozinho fica por último.
// Dentro da seção, os ícones seguem a ordem das regras e depois o nome.


public static class Secoes
{
    const uint SVSI_POSITIONITEM = 0x80;
    const uint FWF_AUTOARRANGE = 0x1;

    public class Secao
    {
        public string Nome;
        public int Col = -1, Lin = -1, Larg, Alt;   // em células da grade, a partir de 0; Alt inclui o título
        public List<string> Regras = new List<string>();
        public List<Programa.Icone> Icones = new List<Programa.Icone>();
        public int Capacidade { get { return Larg * (Alt - 1); } }
    }

    [DllImport("user32.dll")] static extern int GetSystemMetrics(int indice);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool SystemParametersInfo(uint acao, uint param, string texto, uint ini);
    [DllImport("user32.dll")]
    static extern bool SystemParametersInfo(uint acao, uint param, ref Programa.RETANGULO ret, uint ini);

    static bool Casa(string nome, string regra)
    {
        if (regra.IndexOfAny(new[] { '*', '?' }) < 0) return string.Equals(nome, regra, StringComparison.OrdinalIgnoreCase);
        string re = "^" + Regex.Escape(regra).Replace("\\*", ".*").Replace("\\?", ".") + "$";
        return Regex.IsMatch(nome, re, RegexOptions.IgnoreCase);
    }

    // minúsculas, sem acento e com espaços simples: "À  Direita de" -> "a direita de"
    static string Normalizar(string texto)
    {
        string d = texto.Trim().ToLowerInvariant().Normalize(NormalizationForm.FormD);
        var sb = new StringBuilder();
        foreach (char c in d)
            if (System.Globalization.CharUnicodeInfo.GetUnicodeCategory(c) != System.Globalization.UnicodeCategory.NonSpacingMark) sb.Append(c);
        return Regex.Replace(sb.ToString(), "\\s+", " ");
    }

    static int Numero(string valor, int nLinha)
    {
        int n;
        if (!int.TryParse(valor.Trim(), out n) || n < 1) throw new Exception("secoes.txt linha " + nLinha + ": esperava um número (1 ou mais)");
        return n;
    }

    // Lê o secoes.txt. papelBase volta como está escrito no arquivo (pode ser relativo à pasta).
    public static List<Secao> LerConfig(string arquivo, out string papelBase)
    {
        var secoes = new List<Secao>();
        papelBase = null;
        UltimoFeitoEm = null;
        Secao atual = null;
        int nLinha = 0;
        foreach (string bruta in File.ReadAllLines(arquivo, Encoding.UTF8))
        {
            nLinha++;
            string linha = bruta.Trim();
            if (linha.Length == 0 || linha.StartsWith("#")) continue;
            if (linha.StartsWith("[") && linha.EndsWith("]"))
            {
                atual = new Secao { Nome = linha.Substring(1, linha.Length - 2).Trim() };
                secoes.Add(atual);
                continue;
            }
            int igual = linha.IndexOf('=');
            if (igual < 0) throw new Exception("secoes.txt linha " + nLinha + ": esperava 'chave = valor'");
            string chave = Normalizar(linha.Substring(0, igual));
            string valor = linha.Substring(igual + 1).Trim();
            if (chave == "papel") { papelBase = valor; continue; }
            if (chave == "feito em") { UltimoFeitoEm = valor; continue; }
            if (atual == null) throw new Exception("secoes.txt linha " + nLinha + ": falta o [Nome da seção] antes");
            if (chave == "largura") atual.Larg = Numero(valor, nLinha);
            else if (chave == "altura") atual.Alt = Numero(valor, nLinha) + 1; // + a faixa do título
            else if (chave == "coluna") atual.Col = Numero(valor, nLinha) - 1;
            else if (chave == "linha") atual.Lin = Numero(valor, nLinha) - 1;
            else if (chave == "regra") atual.Regras.Add(valor);
            else throw new Exception("secoes.txt linha " + nLinha + ": não conheço '" + chave + "' (use largura, altura, coluna, linha ou regra)");
        }
        return secoes;
    }

    const string CabecalhoConfig =
@"# SEÇÕES DA ÁREA DE TRABALHO
# Este arquivo é gravado pelo Organizador de Ícones (botão ""Editar seções""), mas também pode ser editado à mão.
#
#   [Nome da seção]   o título que aparece na tela
#   largura = 5       quantos ícones lado a lado
#   altura = 2        quantas fileiras de ícones (o título fica em cima, à parte)
#   coluna = 1        coluna da tela onde a seção começa (contando a partir de 1)
#   linha = 1         linha da tela onde fica o título da seção
#   feito em = ...    a tela em que o perfil foi desenhado (só informação)
#   regra = Steam.lnk qual ícone entra na seção. * vale ""qualquer coisa"" (*.url = jogos da Steam).
#                     Nome exato ganha de *; ""regra = *"" recebe os ícones que não têm lugar.
";

    // "feito em" do último arquivo lido: a tela em que o perfil foi desenhado
    public static string UltimoFeitoEm;

    // Grava o perfil na mesma forma que LerConfig lê. Sem feitoEm, mantém o que o arquivo já tinha.
    public static void GravarConfig(string arquivo, string papelBase, List<Secao> secoes, string feitoEm = null)
    {
        if (feitoEm == null && File.Exists(arquivo))
            foreach (string l in File.ReadAllLines(arquivo, Encoding.UTF8))
            {
                int i = l.IndexOf('=');
                if (i > 0 && Normalizar(l.Substring(0, i)) == "feito em") { feitoEm = l.Substring(i + 1).Trim(); break; }
            }
        var sb = new StringBuilder();
        sb.Append(CabecalhoConfig.Replace("\r\n", "\n").Replace("\n", "\r\n"));
        sb.AppendLine();
        if (!string.IsNullOrEmpty(feitoEm)) sb.AppendLine("feito em = " + feitoEm);
        if (!string.IsNullOrEmpty(papelBase)) { sb.AppendLine("papel = " + papelBase); sb.AppendLine(); }
        foreach (var s in secoes)
        {
            sb.AppendLine("[" + s.Nome + "]");
            sb.AppendLine("largura = " + s.Larg);
            sb.AppendLine("altura = " + (s.Alt - 1));
            sb.AppendLine("coluna = " + (s.Col + 1));
            sb.AppendLine("linha = " + (s.Lin + 1));
            foreach (var r in s.Regras) sb.AppendLine("regra = " + r);
            sb.AppendLine();
        }
        File.WriteAllText(arquivo, sb.ToString(), new UTF8Encoding(false));
    }

    public static int Aplicar(string arquivo, bool esperar, bool comPapel, bool soGrade = false)
    {
        string pasta = Path.GetDirectoryName(Path.GetFullPath(arquivo));
        if (Path.GetFileName(pasta).Equals("perfis", StringComparison.OrdinalIgnoreCase)) pasta = Path.GetDirectoryName(pasta);
        UltimoNaoCabe = null;
        string papelBase;
        var secoes = LerConfig(arquivo, out papelBase);
        if (papelBase != null && !Path.IsPathRooted(papelBase)) papelBase = Path.Combine(pasta, papelBase);
        foreach (var s in secoes)
        {
            var falta = new List<string>();
            if (s.Larg < 1) falta.Add("largura");
            if (s.Alt < 2) falta.Add("altura");
            if (s.Col < 0) falta.Add("coluna");
            if (s.Lin < 0) falta.Add("linha");
            if (falta.Count > 0) throw new Exception("seção [" + s.Nome + "]: falta " + string.Join(", ", falta));
        }

        var visao = Programa.EsperarAreaDeTrabalho(esperar);
        PONTO e = new PONTO(); visao.GetSpacing(ref e);
        int sx = e.x, sy = e.y;
        var icones = Programa.LerIcones(visao);

        // deslocamento do ícone dentro da célula (o mais comum entre os ícones atuais)
        int offX = icones.GroupBy(i => ((i.X % sx) + sx) % sx).OrderByDescending(g => g.Count()).First().Key;
        int offY = icones.GroupBy(i => ((i.Y % sy) + sy) % sy).OrderByDescending(g => g.Count()).First().Key;

        var trab = new Programa.RETANGULO(); SystemParametersInfo(0x30, 0, ref trab, 0);
        int colunas = (trab.dir - trab.esq) / sx, linhas = (trab.baixo - trab.topo) / sy;
        // perfil maior que a tela: não mexe em nada (senão os ícones iriam para fora da tela)
        UltimoNaoCabe = Perfis.NaoCabe(secoes, colunas, linhas);
        if (UltimoNaoCabe != null)
        {
            Programa.LiberarPidls(icones);
            Programa.Log("Não arrumei: " + UltimoNaoCabe);
            return 3;
        }
        for (int a = 0; a < secoes.Count; a++)
            for (int b = a + 1; b < secoes.Count; b++)
            {
                Secao x = secoes[a], y = secoes[b];
                if (x.Col < y.Col + y.Larg && y.Col < x.Col + x.Larg && x.Lin < y.Lin + y.Alt && y.Lin < x.Lin + x.Alt)
                    Programa.Log("Aviso: as seções [" + x.Nome + "] e [" + y.Nome + "] estão uma em cima da outra.");
            }

        // distribui: nome exato primeiro, depois curingas na ordem do arquivo, e "*" sozinho por último
        var semSecao = new List<Programa.Icone>();
        foreach (var ic in icones)
        {
            Secao dona = secoes.FirstOrDefault(s => s.Regras.Any(r => r.IndexOfAny(new[] { '*', '?' }) < 0 && Casa(ic.Nome, r)))
                      ?? secoes.FirstOrDefault(s => s.Regras.Any(r => r != "*" && Casa(ic.Nome, r)))
                      ?? secoes.FirstOrDefault(s => s.Regras.Contains("*"));
            if (dona == null) semSecao.Add(ic); else dona.Icones.Add(ic);
        }

        if (soGrade)
        {
            // lista de nomes para copiar nas regras, agrupada pela seção onde cada ícone está hoje
            var sb = new StringBuilder();
            sb.AppendLine("NOMES DOS ÍCONES DA ÁREA DE TRABALHO");
            sb.AppendLine("Para mudar um ícone de seção, copie o nome dele para uma linha \"regra = ...\" da seção certa no secoes.txt.");
            sb.AppendLine("A tela tem " + colunas + " colunas e " + linhas + " linhas (os números aparecem na grade do papel de parede).");
            foreach (var s in secoes)
            {
                sb.AppendLine();
                sb.AppendLine("[" + s.Nome + "]   largura " + s.Larg + ", altura " + (s.Alt - 1) + ", coluna " + (s.Col + 1) + ", linha " + (s.Lin + 1));
                foreach (var ic in s.Icones.OrderBy(i => i.Nome, StringComparer.CurrentCultureIgnoreCase)) sb.AppendLine("  " + ic.Nome);
            }
            if (semSecao.Count > 0)
            {
                sb.AppendLine();
                sb.AppendLine("[sem seção]");
                foreach (var ic in semSecao) sb.AppendLine("  " + ic.Nome);
            }
            string lista = Path.Combine(pasta, "nomes-dos-icones.txt");
            File.WriteAllText(lista, sb.ToString(), new UTF8Encoding(true));
            Programa.LiberarPidls(icones);
            GerarPapel(secoes, pasta, papelBase, sx, sy, trab, colunas, linhas);
            Programa.Log("Grade numerada no papel de parede: " + colunas + " colunas x " + linhas + " linhas. "
                + "Para voltar ao normal, clique em \"Arrumar agora\".");
            try { System.Diagnostics.Process.Start("notepad.exe", "\"" + lista + "\""); } catch { }
            return 0;
        }

        var pidls = new List<IntPtr>();
        var pontos = new List<PONTO>();
        var naoCouberam = new List<string>();
        foreach (var s in secoes)
        {
            var ordenados = s.Icones.OrderBy(i => s.Regras.FindIndex(r => Casa(i.Nome, r))).ThenBy(i => i.Nome, StringComparer.CurrentCultureIgnoreCase).ToList();
            for (int k = 0; k < ordenados.Count; k++)
            {
                if (k >= s.Capacidade) { naoCouberam.Add(ordenados[k].Nome + " (" + s.Nome + ")"); continue; }
                int c = s.Col + k % s.Larg, l = s.Lin + 1 + k / s.Larg;
                pidls.Add(ordenados[k].Pidl);
                pontos.Add(new PONTO { x = c * sx + offX, y = l * sy + offY });
            }
            Programa.Log("  " + s.Nome + ": " + Math.Min(ordenados.Count, s.Capacidade) + " de " + s.Capacidade + " lugares");
        }

        if (visao.GetAutoArrange() == 0) visao.SetCurrentFolderFlags(FWF_AUTOARRANGE, 0);
        // duas passadas: na 1ª um ícone pode esbarrar noutro que ainda não saiu do lugar
        for (int passo = 0; passo < 2; passo++)
        {
            if (pidls.Count > 0) visao.SelectAndPositionItems((uint)pidls.Count, pidls.ToArray(), pontos.ToArray(), SVSI_POSITIONITEM);
            Thread.Sleep(100);
        }
        try { visao.SelectItem(0, 4 /* SVSI_DESELECTOTHERS */); visao.SelectItem(0, 0); } catch { } // tira a seleção
        Programa.LiberarPidls(icones);

        UltimoTotal = pidls.Count; UltimasSecoes = secoes.Count; UltimosSemLugar = semSecao.Count + naoCouberam.Count;
        Programa.Log("Seções aplicadas: " + pidls.Count + " ícones posicionados."
            + (semSecao.Count > 0 ? " Sem seção (ficaram onde estavam): " + string.Join(", ", semSecao.Select(i => i.Nome)) + "." : "")
            + (naoCouberam.Count > 0 ? " Não couberam: " + string.Join(", ", naoCouberam) + "." : ""));

        if (comPapel) GerarPapel(secoes, pasta, papelBase, sx, sy, trab, 0, 0);
        return 0;
    }


    public static int UltimoTotal, UltimasSecoes, UltimosSemLugar;
    public static string UltimoNaoCabe;   // motivo, quando o perfil não coube na tela

    // Lê onde cada ícone está agora e grava no secoes.txt a seção de cada um, na ordem em que
    // a pessoa arrumou (de cima para baixo, da esquerda para a direita). Depois alinha tudo.
    public static string GravarPosicoes(string arquivo)
    {
        if (arquivo == null || !File.Exists(arquivo)) return "Esta tela ainda não tem perfil. Clique em \"Editar seções\" primeiro.";
        string papel;
        var secoes = LerConfig(arquivo, out papel);
        var g = MedirGrade();
        var icones = Programa.IconesNaTela();
        var naTela = new HashSet<string>(icones.Select(i => i.Nome), StringComparer.OrdinalIgnoreCase);

        var porSecao = new Dictionary<Secao, List<Tuple<int, int, string>>>();
        foreach (var s in secoes) porSecao[s] = new List<Tuple<int, int, string>>();
        int dentro = 0, fora = 0;
        foreach (var i in icones)
        {
            int c = (i.X - g.Esq) / g.Sx, l = (i.Y - g.Topo) / g.Sy;
            var dona = secoes.FirstOrDefault(s => c >= s.Col && c < s.Col + s.Larg && l >= s.Lin && l < s.Lin + s.Alt);
            if (dona == null) { fora++; continue; }
            porSecao[dona].Add(Tuple.Create(l, c, i.Nome));
            dentro++;
        }
        foreach (var s in secoes)
        {
            var novas = porSecao[s].OrderBy(t => t.Item1).ThenBy(t => t.Item2).Select(t => t.Item3).ToList();
            // nomes exatos de ícones que não estão na tela agora continuam valendo
            foreach (var r in s.Regras) if (r.IndexOfAny(new[] { '*', '?' }) < 0 && !naTela.Contains(r) && !novas.Contains(r)) novas.Add(r);
            // regras com * ficam por último
            foreach (var r in s.Regras) if (r.IndexOfAny(new[] { '*', '?' }) >= 0) novas.Add(r);
            s.Regras = novas;
        }
        GravarConfig(arquivo, papel, secoes);
        Aplicar(arquivo, false, true);
        Programa.Log("Posições gravadas: " + dentro + " ícones dentro das seções, " + fora + " fora.");
        return "Gravado: " + dentro + " ícones com lugar marcado." + (fora > 0 ? " " + fora + " estavam fora dos painéis e seguem as regras gerais." : "");
    }

    // Medidas da grade da área de trabalho, para o configurador desenhar por cima dela.
    public class Grade { public int Esq, Topo, Sx, Sy, Colunas, Linhas; }
    public static Grade MedirGrade()
    {
        var visao = Programa.PegarVisaoDaAreaDeTrabalho();
        PONTO e = new PONTO(); visao.GetSpacing(ref e);
        var trab = new Programa.RETANGULO(); SystemParametersInfo(0x30, 0, ref trab, 0);
        return new Grade { Esq = trab.esq, Topo = trab.topo, Sx = e.x, Sy = e.y,
            Colunas = (trab.dir - trab.esq) / e.x, Linhas = (trab.baixo - trab.topo) / e.y };
    }

    // Papel de parede só com a imagem de fundo, sem painéis (o configurador desenha os painéis por cima).
    public static void PapelLimpo(string pasta, string papelBase)
    {
        if (papelBase != null && !Path.IsPathRooted(papelBase)) papelBase = Path.Combine(pasta, papelBase);
        var g = MedirGrade();
        var trab = new Programa.RETANGULO { esq = g.Esq, topo = g.Topo };
        GerarPapel(new List<Secao>(), pasta, papelBase, g.Sx, g.Sy, trab, 0, 0);
    }

    // Grade numerada: linhas finas entre as células, números grandes nas bordas
    // e, em cada célula, "coluna, linha" pequeno, para achar o número sem contar.
    static void DesenharGrade(Graphics g, int sx, int sy, Programa.RETANGULO trab, int colunas, int linhas, float escala)
    {
        using (var traco = new Pen(Color.FromArgb(90, 255, 220, 80), 1.5f * escala))
        using (var fonteBorda = new Font("Segoe UI Semibold", 24f * escala, FontStyle.Regular, GraphicsUnit.Pixel))
        using (var fonteCelula = new Font("Segoe UI", 15f * escala, FontStyle.Regular, GraphicsUnit.Pixel))
        using (var fundoBorda = new SolidBrush(Color.FromArgb(210, 255, 200, 40)))
        using (var textoBorda = new SolidBrush(Color.FromArgb(255, 20, 20, 20)))
        using (var textoCelula = new SolidBrush(Color.FromArgb(170, 255, 230, 120)))
        {
            var centro = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
            int x0 = trab.esq, y0 = trab.topo;
            for (int c = 0; c <= colunas; c++) g.DrawLine(traco, x0 + c * sx, y0, x0 + c * sx, y0 + linhas * sy);
            for (int l = 0; l <= linhas; l++) g.DrawLine(traco, x0, y0 + l * sy, x0 + colunas * sx, y0 + l * sy);

            for (int c = 0; c < colunas; c++)
                for (int l = 0; l < linhas; l++)
                    g.DrawString((c + 1) + ", " + (l + 1), fonteCelula, textoCelula,
                        new RectangleF(x0 + c * sx, y0 + l * sy + sy * 0.62f, sx, sy * 0.38f), centro);

            float b = 34 * escala; // tamanho da etiqueta da borda
            for (int c = 0; c < colunas; c++)
            {
                foreach (float y in new[] { y0 + 2f, y0 + linhas * sy - b - 2f })
                {
                    var r = new RectangleF(x0 + c * sx + (sx - b * 1.3f) / 2, y, b * 1.3f, b);
                    g.FillRectangle(fundoBorda, r);
                    g.DrawString((c + 1).ToString(), fonteBorda, textoBorda, r, centro);
                }
            }
            for (int l = 0; l < linhas; l++)
            {
                foreach (float x in new[] { x0 + 2f, x0 + colunas * sx - b * 1.3f - 2f })
                {
                    var r = new RectangleF(x, y0 + l * sy + (sy - b) / 2, b * 1.3f, b);
                    g.FillRectangle(fundoBorda, r);
                    g.DrawString((l + 1).ToString(), fonteBorda, textoBorda, r, centro);
                }
            }
        }
    }

    static void GerarPapel(List<Secao> secoes, string pasta, string papelBase, int sx, int sy, Programa.RETANGULO trab, int colunas, int linhas)
    {
        int W = GetSystemMetrics(0), H = GetSystemMetrics(1);
        string saida = Path.Combine(pasta, colunas > 0 ? "papel-de-parede-com-grade.jpg" : "papel-de-parede-com-secoes.jpg");
        using (var tela = new Bitmap(W, H))
        using (var g = Graphics.FromImage(tela))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;

            if (papelBase != null && File.Exists(papelBase))
            {
                using (var img = Image.FromFile(papelBase))
                {
                    float esc = Math.Max((float)W / img.Width, (float)H / img.Height); // preencher, cortando as sobras
                    float w = img.Width * esc, h = img.Height * esc;
                    g.DrawImage(img, (W - w) / 2, (H - h) / 2, w, h);
                }
            }
            else
            {
                using (var fundo = new LinearGradientBrush(new Rectangle(0, 0, W, H), Color.FromArgb(24, 28, 38), Color.FromArgb(40, 48, 66), 60f))
                    g.FillRectangle(fundo, 0, 0, W, H);
            }

            float escala = sy / 122f;
            using (var painel = new SolidBrush(Color.FromArgb(120, 10, 14, 22)))
            using (var borda = new Pen(Color.FromArgb(70, 255, 255, 255), 2f * escala))
            using (var fonte = new Font("Segoe UI Semibold", 30f * escala, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var texto = new SolidBrush(Color.FromArgb(235, 255, 255, 255)))
            using (var sombra = new SolidBrush(Color.FromArgb(140, 0, 0, 0)))
            using (var linhaTitulo = new Pen(Color.FromArgb(110, 255, 255, 255), 2f * escala))
            {
                foreach (var s in secoes)
                {
                    float m = 6 * escala;
                    var r = new RectangleF(trab.esq + s.Col * sx + m, trab.topo + s.Lin * sy + m, s.Larg * sx - 2 * m, s.Alt * sy - 2 * m);
                    using (var caminho = Arredondado(r, 18 * escala))
                    {
                        g.FillPath(painel, caminho);
                        g.DrawPath(borda, caminho);
                    }
                    float tx = r.X + 22 * escala, ty = r.Y + sy * 0.5f - fonte.Size * 0.75f;
                    g.DrawString(s.Nome, fonte, sombra, tx + 2 * escala, ty + 2 * escala);
                    g.DrawString(s.Nome, fonte, texto, tx, ty);
                    float yl = r.Y + sy * 0.5f + fonte.Size * 0.75f;
                    g.DrawLine(linhaTitulo, tx, yl, r.Right - 22 * escala, yl);
                }
            }

            if (colunas > 0) DesenharGrade(g, sx, sy, trab, colunas, linhas, escala);

            var jpeg = ImageCodecInfo.GetImageEncoders().First(c => c.FormatID == ImageFormat.Jpeg.Guid);
            var par = new EncoderParameters(1);
            par.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 95L);
            tela.Save(saida, jpeg, par);
        }
        // 0x14 = SPI_SETDESKWALLPAPER; 3 = gravar no perfil e avisar o sistema
        if (!SystemParametersInfo(0x14, 0, saida, 3)) Programa.Log("Aviso: não consegui trocar o papel de parede.");
        else Programa.Log("Papel de parede: " + saida);
    }

    static GraphicsPath Arredondado(RectangleF r, float raio)
    {
        var p = new GraphicsPath();
        float d = raio * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }
}

// ======================================================================
// Interface: janela principal e editor de seções em tela cheia
// ======================================================================

public static class Tema
{
    public static readonly Color Fundo = Color.FromArgb(20, 23, 29);
    public static readonly Color Cartao = Color.FromArgb(30, 35, 44);
    public static readonly Color CartaoHover = Color.FromArgb(39, 46, 58);
    public static readonly Color Borda = Color.FromArgb(48, 56, 70);
    public static readonly Color Texto = Color.FromArgb(234, 238, 244);
    public static readonly Color TextoFraco = Color.FromArgb(150, 160, 176);
    public static readonly Color Destaque = Color.FromArgb(92, 141, 255);
    public static readonly Color DestaqueHover = Color.FromArgb(118, 160, 255);
    public static readonly Color Perigo = Color.FromArgb(240, 110, 110);
    public static float Escala = 1f;
    public static int S(float v) { return (int)Math.Round(v * Escala); }

    static string fonteIcones;
    public static string FonteIcones
    {
        get
        {
            if (fonteIcones == null)
            {
                fonteIcones = "Segoe MDL2 Assets";
                using (var f = new InstalledFontCollection())
                    foreach (var fam in f.Families) if (fam.Name == "Segoe Fluent Icons") { fonteIcones = fam.Name; break; }
            }
            return fonteIcones;
        }
    }

    public static Font Fonte(float tamanho, bool forte = false)
    {
        return new Font(forte ? "Segoe UI Semibold" : "Segoe UI", tamanho * Escala, FontStyle.Regular, GraphicsUnit.Pixel);
    }

    public static GraphicsPath Arredondado(RectangleF r, float raio)
    {
        var p = new GraphicsPath();
        float d = Math.Min(raio * 2, Math.Min(r.Width, r.Height));
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int valor, int tamanho);

    // Barra de título escura e cantos arredondados do Windows 11 (no Windows 10 só a barra escura).
    public static void JanelaEscura(Form f)
    {
        int sim = 1, redondo = 2;
        try { DwmSetWindowAttribute(f.Handle, 20, ref sim, 4); } catch { }
        try { DwmSetWindowAttribute(f.Handle, 33, ref redondo, 4); } catch { }
    }

    public static void Suave(Graphics g)
    {
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.TextRenderingHint = TextRenderingHint.ClearTypeGridFit;
    }
}

// Botão arredondado, com cor de destaque ou discreto.
public class Botao : Control
{
    public bool Principal;
    bool sobre;
    public Botao(string texto, bool principal)
    {
        Text = texto; Principal = principal;
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        Cursor = Cursors.Hand;
        Font = Tema.Fonte(14, true);
        Size = new Size(Tema.S(140), Tema.S(38));
        BackColor = Color.Transparent;
    }
    protected override void OnMouseEnter(EventArgs e) { sobre = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { sobre = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Tema.Suave(g);
        var r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
        Color fundo = Principal ? (sobre ? Tema.DestaqueHover : Tema.Destaque) : (sobre ? Tema.CartaoHover : Tema.Cartao);
        using (var p = Tema.Arredondado(r, Tema.S(8)))
        using (var b = new SolidBrush(fundo))
        using (var borda = new Pen(Principal ? fundo : Tema.Borda))
        { g.FillPath(b, p); g.DrawPath(borda, p); }
        TextRenderer.DrawText(g, Text, Font, Rectangle.Round(r), Principal ? Color.White : Tema.Texto,
            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine);
    }
}

// Cartão grande da janela principal: ícone, título, descrição e, se for o caso, um interruptor.
public class Cartao : Control
{
    public string Icone, Titulo, Descricao;
    public bool TemInterruptor, Ligado;
    public string Seta = "\uE76C";
    bool sobre;
    public Cartao(string icone, string titulo, string descricao)
    {
        Icone = icone; Titulo = titulo; Descricao = descricao;
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent;
        Cursor = Cursors.Hand;
    }
    protected override void OnMouseEnter(EventArgs e) { sobre = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { sobre = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Tema.Suave(g);
        var r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
        using (var p = Tema.Arredondado(r, Tema.S(12)))
        using (var b = new SolidBrush(sobre ? Tema.CartaoHover : Tema.Cartao))
        using (var borda = new Pen(sobre ? Color.FromArgb(70, 92, 141, 255) : Tema.Borda))
        { g.FillPath(b, p); g.DrawPath(borda, p); }

        // ícone num quadradinho com a cor de destaque
        int q = Tema.S(44), m = Tema.S(18);
        var rq = new RectangleF(m, (Height - q) / 2f, q, q);
        using (var p = Tema.Arredondado(rq, Tema.S(10)))
        using (var b = new SolidBrush(Color.FromArgb(40, 92, 141, 255)))
            g.FillPath(b, p);
        using (var fi = new Font(Tema.FonteIcones, Tema.S(20), FontStyle.Regular, GraphicsUnit.Pixel))
            TextRenderer.DrawText(g, Icone, fi, Rectangle.Round(rq), Tema.Destaque, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);

        int xTexto = m + q + Tema.S(16);
        int larguraTexto = Width - xTexto - Tema.S(TemInterruptor ? 96 : 56);
        using (var ft = Tema.Fonte(16, true))
        using (var fd = Tema.Fonte(13))
        {
            int alturaT = ft.Height, alturaD = fd.Height * 2;
            int y = (Height - alturaT - alturaD - Tema.S(2)) / 2;
            TextRenderer.DrawText(g, Titulo, ft, new Rectangle(xTexto, y, larguraTexto, alturaT), Tema.Texto, TextFormatFlags.Left | TextFormatFlags.EndEllipsis);
            TextRenderer.DrawText(g, Descricao, fd, new Rectangle(xTexto, y + alturaT + Tema.S(2), larguraTexto, alturaD), Tema.TextoFraco, TextFormatFlags.Left | TextFormatFlags.WordBreak);
        }

        if (TemInterruptor)
        {
            float w = Tema.S(46), h = Tema.S(24);
            var ri = new RectangleF(Width - w - Tema.S(22), (Height - h) / 2f, w, h);
            using (var p = Tema.Arredondado(ri, h / 2))
            using (var b = new SolidBrush(Ligado ? Tema.Destaque : Color.FromArgb(55, 62, 76)))
                g.FillPath(b, p);
            float d = h - Tema.S(6);
            float x = Ligado ? ri.Right - d - Tema.S(3) : ri.X + Tema.S(3);
            using (var b = new SolidBrush(Color.White)) g.FillEllipse(b, x, ri.Y + Tema.S(3), d, d);
        }
        else
        {
            using (var fs = new Font(Tema.FonteIcones, Tema.S(12), FontStyle.Regular, GraphicsUnit.Pixel))
                TextRenderer.DrawText(g, Seta, fs, new Rectangle(Width - Tema.S(44), 0, Tema.S(24), Height), Tema.TextoFraco, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
        }
    }
}

// Caixinha escura para digitar o nome de uma seção.
public class PerguntaNome : Form
{
    TextBox caixa;
    public string Resposta { get { return caixa.Text.Trim(); } }
    public PerguntaNome(string titulo, string valor)
    {
        Text = titulo;
        FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = false; MinimizeBox = false; ShowInTaskbar = false;
        StartPosition = FormStartPosition.CenterScreen; TopMost = true;
        BackColor = Tema.Fundo; ClientSize = new Size(Tema.S(380), Tema.S(150));
        var rotulo = new Label { Text = titulo.ToLower().Contains("perfil") ? "Nome do perfil" : "Nome da seção", ForeColor = Tema.TextoFraco, Font = Tema.Fonte(13), AutoSize = true, Location = new Point(Tema.S(20), Tema.S(18)) };
        caixa = new TextBox { Text = valor, Font = Tema.Fonte(16), BackColor = Tema.Cartao, ForeColor = Tema.Texto, BorderStyle = BorderStyle.FixedSingle,
            Location = new Point(Tema.S(20), Tema.S(42)), Width = Tema.S(340) };
        var ok = new Botao("OK", true) { Location = new Point(Tema.S(240), Tema.S(96)), Size = new Size(Tema.S(120), Tema.S(36)) };
        var cancelar = new Botao("Cancelar", false) { Location = new Point(Tema.S(110), Tema.S(96)), Size = new Size(Tema.S(120), Tema.S(36)) };
        ok.Click += (s, e) => { if (Resposta.Length > 0) { DialogResult = DialogResult.OK; Close(); } };
        cancelar.Click += (s, e) => { DialogResult = DialogResult.Cancel; Close(); };
        caixa.KeyDown += (s, e) =>
        {
            if (e.KeyCode == Keys.Enter && Resposta.Length > 0) { DialogResult = DialogResult.OK; Close(); e.SuppressKeyPress = true; }
            if (e.KeyCode == Keys.Escape) { DialogResult = DialogResult.Cancel; Close(); }
        };
        Controls.AddRange(new Control[] { rotulo, caixa, ok, cancelar });
        HandleCreated += (s, e) => Tema.JanelaEscura(this);
        Shown += (s, e) => { caixa.Focus(); caixa.SelectAll(); };
    }
}

// Cores do menu do botão direito, no tema escuro.
public class MenuEscuro : ToolStripProfessionalRenderer
{
    public MenuEscuro() : base(new Cores()) { }
    protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) { e.TextColor = Tema.Texto; base.OnRenderItemText(e); }
    class Cores : ProfessionalColorTable
    {
        public override Color ToolStripDropDownBackground { get { return Tema.Cartao; } }
        public override Color ImageMarginGradientBegin { get { return Tema.Cartao; } }
        public override Color ImageMarginGradientMiddle { get { return Tema.Cartao; } }
        public override Color ImageMarginGradientEnd { get { return Tema.Cartao; } }
        public override Color MenuBorder { get { return Tema.Borda; } }
        public override Color MenuItemBorder { get { return Tema.CartaoHover; } }
        public override Color MenuItemSelected { get { return Tema.CartaoHover; } }
        public override Color SeparatorDark { get { return Tema.Borda; } }
        public override Color CheckBackground { get { return Color.FromArgb(60, 92, 141, 255); } }
        public override Color CheckSelectedBackground { get { return Color.FromArgb(90, 92, 141, 255); } }
    }
}

// Editor em tela cheia: a pessoa desenha as seções por cima da área de trabalho, presas à grade real.
public class EditorDeSecoes : Form
{
    readonly Secoes.Grade grade;
    readonly List<Secoes.Secao> secoes;
    Secoes.Secao selecionada;
    enum Modo { Nada, Criando, Movendo, Redimensionando }
    Modo modo = Modo.Nada;
    Point celulaInicio;            // onde o mouse desceu (em células)
    Rectangle original;            // seção antes de mover/redimensionar (em células)
    Rectangle criando;             // seção sendo desenhada (em células)
    Botao salvar, cancelar;
    Rectangle barra;               // faixa com as instruções, em pixels

    public EditorDeSecoes(Secoes.Grade g, List<Secoes.Secao> atuais)
    {
        grade = g;
        secoes = atuais;
        FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.Manual; ShowInTaskbar = false; TopMost = true;
        Bounds = new Rectangle(g.Esq, g.Topo, g.Colunas * g.Sx, g.Linhas * g.Sy);
        BackColor = Color.FromArgb(10, 13, 18);
        Opacity = 0.86;
        KeyPreview = true;
        DoubleBuffered = true;

        int lb = Tema.S(900), ab = Tema.S(64);
        barra = new Rectangle((Width - lb) / 2, Tema.S(16), lb, ab);
        salvar = new Botao("Salvar seções", true) { Size = new Size(Tema.S(150), Tema.S(40)) };
        cancelar = new Botao("Cancelar", false) { Size = new Size(Tema.S(110), Tema.S(40)) };
        salvar.Location = new Point(barra.Right - salvar.Width - Tema.S(12), barra.Y + (ab - salvar.Height) / 2);
        cancelar.Location = new Point(salvar.Left - cancelar.Width - Tema.S(8), salvar.Top);
        salvar.Click += (s, e) => { DialogResult = DialogResult.OK; Close(); };
        cancelar.Click += (s, e) => { DialogResult = DialogResult.Cancel; Close(); };
        Controls.Add(salvar); Controls.Add(cancelar);

        KeyDown += (s, e) =>
        {
            if (e.KeyCode == Keys.Escape) { DialogResult = DialogResult.Cancel; Close(); }
            if (e.KeyCode == Keys.Delete && selecionada != null) { secoes.Remove(selecionada); selecionada = null; Invalidate(); }
        };
    }

    Rectangle EmPixels(Rectangle c) { return new Rectangle(c.X * grade.Sx, c.Y * grade.Sy, c.Width * grade.Sx, c.Height * grade.Sy); }
    static Rectangle Celulas(Secoes.Secao s) { return new Rectangle(s.Col, s.Lin, s.Larg, s.Alt); }
    Point Celula(Point p)
    {
        return new Point(Math.Max(0, Math.Min(grade.Colunas - 1, p.X / grade.Sx)), Math.Max(0, Math.Min(grade.Linhas - 1, p.Y / grade.Sy)));
    }
    Rectangle Canto(Secoes.Secao s)
    {
        var r = EmPixels(Celulas(s)); int t = Tema.S(22);
        return new Rectangle(r.Right - t, r.Bottom - t, t, t);
    }
    Secoes.Secao SecaoEm(Point p)
    {
        for (int i = secoes.Count - 1; i >= 0; i--) if (EmPixels(Celulas(secoes[i])).Contains(p)) return secoes[i];
        return null;
    }
    bool Sobrepoe(Secoes.Secao s)
    {
        foreach (var o in secoes) if (o != s && Celulas(o).IntersectsWith(Celulas(s))) return true;
        return false;
    }

    protected override void OnMouseDown(MouseEventArgs e)
    {
        base.OnMouseDown(e);
        if (barra.Contains(e.Location)) return;
        var s = SecaoEm(e.Location);
        if (e.Button == MouseButtons.Right) { if (s != null) { selecionada = s; Invalidate(); MostrarMenu(s, e.Location); } return; }
        if (e.Button != MouseButtons.Left) return;
        celulaInicio = Celula(e.Location);
        if (s != null)
        {
            selecionada = s; original = Celulas(s);
            modo = Canto(s).Contains(e.Location) ? Modo.Redimensionando : Modo.Movendo;
        }
        else
        {
            selecionada = null; modo = Modo.Criando;
            criando = new Rectangle(celulaInicio.X, celulaInicio.Y, 1, 2);
        }
        Invalidate();
    }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        base.OnMouseMove(e);
        var c = Celula(e.Location);
        if (modo == Modo.Nada)
        {
            var s = SecaoEm(e.Location);
            Cursor = s == null ? Cursors.Cross : (Canto(s).Contains(e.Location) ? Cursors.SizeNWSE : Cursors.SizeAll);
            return;
        }
        if (modo == Modo.Criando)
        {
            int x0 = Math.Min(celulaInicio.X, c.X), y0 = Math.Min(celulaInicio.Y, c.Y);
            criando = new Rectangle(x0, y0, Math.Abs(c.X - celulaInicio.X) + 1, Math.Max(2, Math.Abs(c.Y - celulaInicio.Y) + 1));
            if (criando.Bottom > grade.Linhas) criando.Y = grade.Linhas - criando.Height;
        }
        else if (modo == Modo.Movendo)
        {
            selecionada.Col = Math.Max(0, Math.Min(grade.Colunas - original.Width, original.X + c.X - celulaInicio.X));
            selecionada.Lin = Math.Max(0, Math.Min(grade.Linhas - original.Height, original.Y + c.Y - celulaInicio.Y));
        }
        else if (modo == Modo.Redimensionando)
        {
            selecionada.Larg = Math.Max(1, Math.Min(grade.Colunas - original.X, original.Width + c.X - celulaInicio.X));
            selecionada.Alt = Math.Max(2, Math.Min(grade.Linhas - original.Y, original.Height + c.Y - celulaInicio.Y));
        }
        Invalidate();
    }

    protected override void OnMouseUp(MouseEventArgs e)
    {
        base.OnMouseUp(e);
        if (modo == Modo.Criando)
        {
            modo = Modo.Nada;
            var nova = new Secoes.Secao { Col = criando.X, Lin = criando.Y, Larg = criando.Width, Alt = criando.Height };
            Invalidate();
            using (var p = new PerguntaNome("Nova seção", ""))
                if (p.ShowDialog(this) == DialogResult.OK) { nova.Nome = p.Resposta; secoes.Add(nova); selecionada = nova; }
        }
        modo = Modo.Nada;
        Invalidate();
    }

    protected override void OnMouseDoubleClick(MouseEventArgs e)
    {
        base.OnMouseDoubleClick(e);
        var s = SecaoEm(e.Location);
        if (s != null) Renomear(s);
    }

    void Renomear(Secoes.Secao s)
    {
        using (var p = new PerguntaNome("Renomear seção", s.Nome))
            if (p.ShowDialog(this) == DialogResult.OK) { s.Nome = p.Resposta; Invalidate(); }
    }

    void MostrarMenu(Secoes.Secao s, Point onde)
    {
        var menu = new ContextMenuStrip { Renderer = new MenuEscuro(), Font = Tema.Fonte(14), ShowImageMargin = false };
        menu.Items.Add("Renomear", null, (a, b) => Renomear(s));
        var novos = new ToolStripMenuItem("Recebe os ícones novos") { Checked = s.Regras.Contains("*") };
        novos.Click += (a, b) =>
        {
            bool marcar = !s.Regras.Contains("*");
            foreach (var o in secoes) o.Regras.RemoveAll(r => r == "*");
            if (marcar) s.Regras.Add("*");
            Invalidate();
        };
        menu.Items.Add(novos);
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("Apagar seção", null, (a, b) => { secoes.Remove(s); selecionada = null; Invalidate(); });
        menu.Show(this, onde);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Tema.Suave(g);
        using (var linha = new Pen(Color.FromArgb(38, 255, 255, 255)))
        {
            for (int c = 0; c <= grade.Colunas; c++) g.DrawLine(linha, c * grade.Sx, 0, c * grade.Sx, grade.Linhas * grade.Sy);
            for (int l = 0; l <= grade.Linhas; l++) g.DrawLine(linha, 0, l * grade.Sy, grade.Colunas * grade.Sx, l * grade.Sy);
        }
        foreach (var s in secoes) DesenharSecao(g, Celulas(s), s.Nome, s == selecionada, Sobrepoe(s), s.Regras.Contains("*"));
        if (modo == Modo.Criando) DesenharSecao(g, criando, "Nova seção", true, false, false);
        DesenharBarra(g);
    }

    void DesenharSecao(Graphics g, Rectangle celulas, string nome, bool ativa, bool conflito, bool recebeNovos)
    {
        var r = EmPixels(celulas);
        var rf = new RectangleF(r.X + Tema.S(4), r.Y + Tema.S(4), r.Width - Tema.S(8), r.Height - Tema.S(8));
        Color cor = conflito ? Tema.Perigo : Tema.Destaque;
        using (var p = Tema.Arredondado(rf, Tema.S(12)))
        using (var b = new SolidBrush(Color.FromArgb(ativa ? 90 : 60, cor)))
        using (var borda = new Pen(Color.FromArgb(ativa ? 255 : 170, cor), Tema.S(ativa ? 3 : 2)))
        { g.FillPath(b, p); g.DrawPath(borda, p); }

        // células onde vão os ícones
        using (var ponto = new Pen(Color.FromArgb(55, 255, 255, 255), Tema.S(1.5f)))
            for (int c = 0; c < celulas.Width; c++)
                for (int l = 1; l < celulas.Height; l++)
                {
                    float cx = r.X + c * grade.Sx + grade.Sx / 2f, cy = r.Y + l * grade.Sy + grade.Sy * 0.42f;
                    float t = Tema.S(46);
                    using (var p = Tema.Arredondado(new RectangleF(cx - t / 2, cy - t / 2, t, t), Tema.S(8))) g.DrawPath(ponto, p);
                }

        using (var ft = Tema.Fonte(22, true))
        using (var fp = Tema.Fonte(13))
        {
            var rt = new Rectangle(r.X + Tema.S(18), r.Y, r.Width - Tema.S(36), grade.Sy);
            TextRenderer.DrawText(g, nome, ft, rt, Color.White, TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);
            string info = celulas.Width + " × " + (celulas.Height - 1) + (recebeNovos ? "   ·   recebe os novos" : "");
            TextRenderer.DrawText(g, info, fp, rt, Color.FromArgb(200, 255, 255, 255), TextFormatFlags.Right | TextFormatFlags.VerticalCenter);
        }
        // alça de redimensionar
        using (var alca = new Pen(Color.FromArgb(220, 255, 255, 255), Tema.S(2)))
        {
            int x = r.Right - Tema.S(10), y = r.Bottom - Tema.S(10);
            g.DrawLine(alca, x - Tema.S(12), y, x, y - Tema.S(12));
            g.DrawLine(alca, x - Tema.S(6), y, x, y - Tema.S(6));
        }
    }

    void DesenharBarra(Graphics g)
    {
        using (var p = Tema.Arredondado(barra, Tema.S(14)))
        using (var b = new SolidBrush(Tema.Fundo))
        using (var borda = new Pen(Tema.Borda))
        { g.FillPath(b, p); g.DrawPath(borda, p); }
        using (var ft = Tema.Fonte(15, true))
        using (var fd = Tema.Fonte(12.5f))
        {
            int x = barra.X + Tema.S(22), w = cancelar.Left - x - Tema.S(12);
            TextRenderer.DrawText(g, "Clique e arraste num espaço vazio para criar uma seção", ft, new Rectangle(x, barra.Y + Tema.S(10), w, Tema.S(22)), Tema.Texto, TextFormatFlags.Left | TextFormatFlags.EndEllipsis);
            TextRenderer.DrawText(g, "Arraste para mover · puxe o canto para o tamanho · clique duplo renomeia · botão direito: opções", fd,
                new Rectangle(x, barra.Y + Tema.S(34), w, Tema.S(20)), Tema.TextoFraco, TextFormatFlags.Left | TextFormatFlags.EndEllipsis);
        }
    }
}

// Janela principal.
public class JanelaPrincipal : Form
{
    readonly string pasta;
    Cartao inicio, vigia, perfil;
    Label status;

    public JanelaPrincipal(string pastaDoProjeto)
    {
        pasta = pastaDoProjeto;
        Text = "Organizador de Ícones";
        FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Tema.Fundo;
        ClientSize = new Size(Tema.S(560), Tema.S(782));
        try { Icon = Icon.ExtractAssociatedIcon(Path.Combine(Environment.SystemDirectory, "imageres.dll")); } catch { }

        var titulo = new Label { Text = "Organizador de Ícones", Font = Tema.Fonte(28, true), ForeColor = Tema.Texto, AutoSize = true, Location = new Point(Tema.S(28), Tema.S(24)), BackColor = Color.Transparent };
        var sub = new Label { Text = "Sua área de trabalho em seções, do jeito que você desenhar.", Font = Tema.Fonte(14), ForeColor = Tema.TextoFraco, AutoSize = true, Location = new Point(Tema.S(30), Tema.S(66)), BackColor = Color.Transparent };
        Controls.Add(titulo); Controls.Add(sub);

        int y = Tema.S(108), h = Tema.S(84), gap = Tema.S(12), w = ClientSize.Width - Tema.S(56);
        perfil = NovoCartao("\uE7F4", "", "", ref y, h, gap, w);
        perfil.Seta = "\uE70D";
        perfil.Click += (s, e) => MenuDePerfis();
        AtualizarPerfil();
        y += Tema.S(8);
        var arrumar = NovoCartao("\uE895", "Arrumar agora", "Coloca cada ícone na sua seção e redesenha os painéis no papel de parede.", ref y, h, gap, w);
        var editar = NovoCartao("\uE70F", "Editar seções", "Desenhe as seções direto na tela, com o mouse.", ref y, h, gap, w);
        var gravar = NovoCartao("\uE74E", "Gravar posição dos ícones", "Arraste os ícones para dentro dos painéis e grave: cada um passa a ter o seu lugar.", ref y, h, gap, w);
        inicio = NovoCartao("\uE7E8", "Arrumar ao iniciar o Windows", "A cada login, os ícones voltam para as suas seções.", ref y, h, gap, w);
        inicio.TemInterruptor = true;
        inicio.Ligado = Programa.InicioLigado();
        vigia = NovoCartao("\uE945", "Arrumar ícones novos sozinho", "Atalho novo na área de trabalho vai na hora para a seção dele, sem reiniciar.", ref y, h, gap, w);
        vigia.TemInterruptor = true;
        vigia.Ligado = Programa.VigiaLigada();

        status = new Label { Font = Tema.Fonte(13), ForeColor = Tema.TextoFraco, AutoSize = false, BackColor = Color.Transparent,
            Location = new Point(Tema.S(30), y + Tema.S(4)), Size = new Size(w, Tema.S(40)) };
        Controls.Add(status);

        var voltar = new LinkLabel { Text = "Voltar como era antes", Font = Tema.Fonte(13), AutoSize = true, BackColor = Color.Transparent,
            LinkColor = Tema.TextoFraco, ActiveLinkColor = Tema.Texto, LinkBehavior = LinkBehavior.HoverUnderline,
            Location = new Point(Tema.S(30), ClientSize.Height - Tema.S(38)) };
        var abrirPasta = new LinkLabel { Text = "Abrir pasta", Font = Tema.Fonte(13), AutoSize = true, BackColor = Color.Transparent,
            LinkColor = Tema.TextoFraco, ActiveLinkColor = Tema.Texto, LinkBehavior = LinkBehavior.HoverUnderline };
        abrirPasta.Location = new Point(ClientSize.Width - Tema.S(30) - TextRenderer.MeasureText("Abrir pasta", abrirPasta.Font).Width, voltar.Top);
        Controls.Add(voltar); Controls.Add(abrirPasta);

        arrumar.Click += (s, e) => Rodar(() => Programa.ArrumarAgora(pasta));
        editar.Click += (s, e) => EditarSecoes();
        gravar.Click += (s, e) => Rodar(() => Programa.GravarPosicoes(pasta));
        inicio.Click += (s, e) =>
        {
            Rodar(() => Programa.LigarInicio(!inicio.Ligado));
            inicio.Ligado = Programa.InicioLigado(); inicio.Invalidate();
        };
        vigia.Click += (s, e) =>
        {
            Rodar(() => Programa.LigarVigia(!vigia.Ligado));
            vigia.Ligado = Programa.VigiaLigada(); vigia.Invalidate();
        };
        voltar.LinkClicked += (s, e) =>
        {
            var r = MessageBox.Show(this, "Os ícones voltam para onde estavam antes do primeiro uso, o papel de parede volta a ser o original e o arranjo automático (ao iniciar e de ícones novos) é desligado.\n\nSuas seções continuam guardadas, para usar de novo quando quiser.",
                "Voltar como era antes", MessageBoxButtons.OKCancel, MessageBoxIcon.Question);
            if (r == DialogResult.OK) { Rodar(() => Programa.VoltarComoEra(pasta)); inicio.Ligado = Programa.InicioLigado(); inicio.Invalidate(); vigia.Ligado = Programa.VigiaLigada(); vigia.Invalidate(); }
        };
        abrirPasta.LinkClicked += (s, e) => { try { System.Diagnostics.Process.Start("explorer.exe", "\"" + pasta + "\""); } catch { } };

        HandleCreated += (s, e) => Tema.JanelaEscura(this);
        Mostrar(Programa.Resumo(pasta));
    }

    // Cartão do topo: qual perfil vale nesta tela e onde ele foi feito.
    void AtualizarPerfil()
    {
        string nome = Perfis.PerfilDaTela(pasta);
        string tela = Perfis.Tela().Replace("x", "×");
        if (nome == null)
        {
            perfil.Titulo = "Esta tela ainda não tem perfil";
            perfil.Descricao = "Tela " + tela + ". Clique para escolher um perfil ou criar um novo.";
        }
        else
        {
            string papel; Secoes.LerConfig(Perfis.Arquivo(pasta, nome), out papel);
            string feito = Secoes.UltimoFeitoEm;
            perfil.Titulo = "Perfil: " + nome;
            perfil.Descricao = "Tela " + tela + (feito != null ? " · feito em " + feito.Replace("x", "×") : "") + ". Clique para trocar.";
        }
        perfil.Invalidate();
    }

    // Lista os perfis: os que não cabem na tela aparecem apagados, com o motivo.
    void MenuDePerfis()
    {
        var menu = new ContextMenuStrip { Renderer = new MenuEscuro(), Font = Tema.Fonte(14), ShowImageMargin = false };
        string atual = Perfis.PerfilDaTela(pasta);
        var grade = Secoes.MedirGrade();
        foreach (string nome in Perfis.Nomes(pasta))
        {
            string papel, motivo;
            List<Secoes.Secao> lista;
            try { lista = Secoes.LerConfig(Perfis.Arquivo(pasta, nome), out papel); motivo = Perfis.NaoCabe(lista, grade.Colunas, grade.Linhas); }
            catch (Exception ex) { motivo = "arquivo com erro: " + ex.Message; }
            string feito = Secoes.UltimoFeitoEm;
            string texto = nome + (feito != null ? "   (feito em " + feito.Replace("x", "×") + ")" : "");
            var item = new ToolStripMenuItem(motivo == null ? texto : texto + "   — não cabe") { Checked = nome == atual, Enabled = motivo == null };
            if (motivo != null) item.ToolTipText = motivo;
            string escolhido = nome;
            item.Click += (a, b) =>
            {
                Perfis.LigarTela(pasta, Perfis.Tela(), escolhido);
                AtualizarPerfil();
                Rodar(() => Programa.ArrumarAgora(pasta));
            };
            menu.Items.Add(item);
        }
        if (menu.Items.Count > 0) menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("Novo perfil…", null, (a, b) => NovoPerfil(null));
        if (atual != null) menu.Items.Add("Duplicar \"" + atual + "\"…", null, (a, b) => NovoPerfil(atual));
        menu.ShowItemToolTips = true;
        menu.Show(perfil, new Point(Tema.S(18), perfil.Height - Tema.S(6)));
    }

    void NovoPerfil(string copiarDe)
    {
        using (var p = new PerguntaNome(copiarDe == null ? "Novo perfil" : "Duplicar perfil", copiarDe == null ? "" : copiarDe + " (cópia)"))
        {
            if (p.ShowDialog(this) != DialogResult.OK) return;
            try { Perfis.Criar(pasta, p.Resposta, copiarDe); }
            catch (Exception ex) { Mostrar("Erro: " + ex.Message); return; }
        }
        AtualizarPerfil();
        if (copiarDe == null) { Mostrar("Perfil criado e ligado a esta tela. Agora desenhe as seções."); EditarSecoes(); }
        else Rodar(() => Programa.ArrumarAgora(pasta));
    }

    Cartao NovoCartao(string icone, string titulo, string descricao, ref int y, int h, int gap, int w)
    {
        var c = new Cartao(icone, titulo, descricao) { Location = new Point(Tema.S(28), y), Size = new Size(w, h) };
        Controls.Add(c);
        y += h + gap;
        return c;
    }

    void Mostrar(string texto) { status.Text = texto; status.ForeColor = texto.StartsWith("Erro") ? Tema.Perigo : Tema.TextoFraco; }

    void Rodar(Func<string> acao)
    {
        Cursor = Cursors.WaitCursor; Enabled = false;
        try { Mostrar(acao()); }
        catch (Exception ex) { Mostrar("Erro: " + ex.Message); Programa.Log("ERRO: " + ex.Message); }
        finally { Enabled = true; Cursor = Cursors.Default; }
    }

    void EditarSecoes()
    {
        string arquivo = Perfis.ArquivoAtual(pasta);
        if (arquivo == null)
        {
            using (var p = new PerguntaNome("Nome do perfil desta tela", "Principal"))
            {
                if (p.ShowDialog(this) != DialogResult.OK) return;
                try { arquivo = Perfis.Criar(pasta, p.Resposta, null); }
                catch (Exception ex) { Mostrar("Erro: " + ex.Message); return; }
            }
            AtualizarPerfil();
        }
        string papel = "papel-de-parede-original.jpg";
        var lista = Secoes.LerConfig(arquivo, out papel);
        if (papel == null) papel = "papel-de-parede-original.jpg";
        var grade = Secoes.MedirGrade();
        Secoes.PapelLimpo(pasta, papel);
        Hide();
        DialogResult r;
        // minimiza as janelas abertas para o editor ficar por cima da área de trabalho, e depois devolve
        object shell = null;
        try { shell = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application")); shell.GetType().InvokeMember("MinimizeAll", System.Reflection.BindingFlags.InvokeMethod, null, shell, null); } catch { }
        System.Threading.Thread.Sleep(400);
        using (var ed = new EditorDeSecoes(grade, lista)) r = ed.ShowDialog();
        try { if (shell != null) shell.GetType().InvokeMember("UndoMinimizeALL", System.Reflection.BindingFlags.InvokeMethod, null, shell, null); } catch { }
        Show(); Activate();
        if (r == DialogResult.OK)
        {
            Secoes.GravarConfig(arquivo, papel, lista, Perfis.FeitoEmAgora());
            AtualizarPerfil();
            Rodar(() => Programa.ArrumarAgora(pasta) + "\nAgora arraste os ícones para os painéis e clique em \"Gravar posição dos ícones\".");
        }
        else Rodar(() => { Programa.ArrumarAgora(pasta); return "Edição cancelada. Nada mudou."; });
    }
}
}
'@
Add-Type -TypeDefinition $codigo -ReferencedAssemblies System.Drawing, System.Windows.Forms
[OrganizarIcones.Programa]::Script = $PSCommandPath

# Ao iniciar o Windows e no atalho "Arrumar": arruma sem abrir janela.
# Arrumar ícones novos sozinho: fica rodando escondido, de olho na área de trabalho.
if ($Vigiar) {
    exit [OrganizarIcones.Programa]::Executar($pasta, 'vigiar', $false)
}
if ($Arrumar -or $Esperar) {
    exit [OrganizarIcones.Programa]::Executar($pasta, 'arrumar', [bool]$Esperar)
}

# Sem parâmetro: abre a janela do programa (e esconde a janela do PowerShell).
[OrganizarIcones.Programa]::EsconderConsole()
[OrganizarIcones.Programa]::AtivarDpi()
[System.Windows.Forms.Application]::EnableVisualStyles()
[OrganizarIcones.Tema]::Escala = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero).DpiX / 96
try { [OrganizarIcones.Programa]::PrepararPrimeiroUso($pasta) }
catch { [OrganizarIcones.Programa]::Log('ERRO no primeiro uso: ' + $_.Exception.Message) }
[System.Windows.Forms.Application]::Run((New-Object OrganizarIcones.JanelaPrincipal $pasta))
