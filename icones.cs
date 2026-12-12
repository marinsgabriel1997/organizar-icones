// Organizar ícones da área de trabalho: salva e restaura a posição de cada atalho.
// Usa a API documentada do Explorer (IFolderView), a mesma do exemplo de Raymond Chen:
// https://devblogs.microsoft.com/oldnewthing/20130318-00/?p=4933
//
// Uso:
//   icones listar
//   icones salvar    <arquivo.txt>
//   icones restaurar <arquivo.txt> [--esperar]
//
// Formato do arquivo (um ícone por linha, editável à mão):
//   x <TAB> y <TAB> nome-do-arquivo
// Linhas começando com # são comentários.

using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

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

    static readonly string pastaDoPrograma = AppDomain.CurrentDomain.BaseDirectory;
    static readonly string arquivoDeLog = Path.Combine(pastaDoPrograma, "icones.log");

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

    static string Resolucao()
    {
        return GetSystemMetrics(0) + "x" + GetSystemMetrics(1);
    }

    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool SystemParametersInfo(uint acao, uint param, StringBuilder texto, uint ini);
    [DllImport("user32.dll")]
    static extern bool SystemParametersInfo(uint acao, uint param, ref RETANGULO ret, uint ini);
    [StructLayout(LayoutKind.Sequential)] public struct RETANGULO { public int esq, topo, dir, baixo; }

    static int Info()
    {
        var visao = PegarVisaoDaAreaDeTrabalho();
        PONTO esp = new PONTO(); visao.GetSpacing(ref esp);
        PONTO pad; visao.GetDefaultSpacing(out pad);
        uint flags; visao.GetCurrentFolderFlags(out flags);
        var trab = new RETANGULO(); SystemParametersInfo(0x30, 0, ref trab, 0);
        var papel = new StringBuilder(1024); SystemParametersInfo(0x73, 1024, papel, 0);
        Console.WriteLine("Tela: " + GetSystemMetrics(0) + "x" + GetSystemMetrics(1) + "  monitores: " + GetSystemMetrics(80));
        Console.WriteLine("Area util: " + trab.esq + "," + trab.topo + " a " + trab.dir + "," + trab.baixo);
        Console.WriteLine("Espacamento: " + esp.x + "x" + esp.y + "  padrao: " + pad.x + "x" + pad.y + "  flags: 0x" + flags.ToString("X"));
        Console.WriteLine("Papel de parede: " + papel);
        return 0;
    }

    static int Listar()
    {
        var visao = PegarVisaoDaAreaDeTrabalho();
        var lista = LerIcones(visao);
        Console.WriteLine("Resolução: " + Resolucao() + "   Auto-organizar: " + (visao.GetAutoArrange() == 0 ? "ligado" : "desligado"));
        foreach (var i in lista) Console.WriteLine(i.X + "\t" + i.Y + "\t" + i.Nome);
        Console.WriteLine(lista.Count + " ícones.");
        LiberarPidls(lista);
        return 0;
    }

    static int Salvar(string arquivo)
    {
        var visao = PegarVisaoDaAreaDeTrabalho();
        var lista = LerIcones(visao);
        lista.Sort((a, b) => a.X != b.X ? a.X.CompareTo(b.X) : a.Y.CompareTo(b.Y));
        var sb = new StringBuilder();
        sb.AppendLine("# Layout da área de trabalho salvo em " + DateTime.Now.ToString("yyyy-MM-dd HH:mm"));
        sb.AppendLine("# resolucao=" + Resolucao());
        sb.AppendLine("# x<TAB>y<TAB>nome");
        foreach (var i in lista) sb.AppendLine(i.X + "\t" + i.Y + "\t" + i.Nome);
        File.WriteAllText(arquivo, sb.ToString(), new UTF8Encoding(false));
        Log("Salvo: " + lista.Count + " ícones em " + Path.GetFullPath(arquivo));
        LiberarPidls(lista);
        return 0;
    }

    static int Restaurar(string arquivo, bool esperar)
    {
        var desejado = new Dictionary<string, PONTO>(StringComparer.OrdinalIgnoreCase);
        string resolucaoSalva = null;
        foreach (string linhaBruta in File.ReadAllLines(arquivo, Encoding.UTF8))
        {
            string linha = linhaBruta.TrimEnd();
            if (linha.StartsWith("# resolucao=")) resolucaoSalva = linha.Substring(12).Trim();
            if (linha.Length == 0 || linha.StartsWith("#")) continue;
            string[] partes = linha.Split(new[] { '\t' }, 3);
            if (partes.Length < 3) continue;
            desejado[partes[2]] = new PONTO { x = int.Parse(partes[0]), y = int.Parse(partes[1]) };
        }

        IFolderView2 visao = null;
        int tentativas = esperar ? 120 : 1;
        for (int t = 0; t < tentativas; t++)
        {
            try
            {
                visao = PegarVisaoDaAreaDeTrabalho();
                int n; visao.ItemCount(2, out n);
                if (n > 0) break;
            }
            catch (Exception e) { if (t == tentativas - 1) throw; if (t == 0) Log("Aguardando a área de trabalho: " + e.Message); }
            visao = null;
            Thread.Sleep(1000);
        }
        if (visao == null) throw new Exception("Área de trabalho não ficou pronta.");
        if (esperar) Thread.Sleep(5000); // deixa o Explorer terminar de carregar o layout dele

        if (resolucaoSalva != null && resolucaoSalva != Resolucao())
            Log("Aviso: layout salvo em " + resolucaoSalva + ", tela atual " + Resolucao() + ". Restaurando mesmo assim.");

        if (visao.GetAutoArrange() == 0)
        {
            visao.SetCurrentFolderFlags(FWF_AUTOARRANGE, 0);
            Log("Auto-organizar desligado (senão o Windows embaralha de novo).");
        }

        var lista = LerIcones(visao);
        int movidos = 0, iguais = 0;
        var novos = new List<string>();
        foreach (var i in lista)
        {
            PONTO alvo;
            if (!desejado.TryGetValue(i.Nome, out alvo)) { novos.Add(i.Nome); continue; }
            if (alvo.x == i.X && alvo.y == i.Y) { iguais++; continue; }
            visao.SelectAndPositionItems(1, new[] { i.Pidl }, new[] { alvo }, SVSI_POSITIONITEM);
            movidos++;
        }
        LiberarPidls(lista);
        Log("Restaurado: " + movidos + " movidos, " + iguais + " já no lugar, " + novos.Count + " fora do layout"
            + (novos.Count > 0 ? " (" + string.Join(", ", novos) + ")" : "") + ".");
        return 0;
    }

    [STAThread]
    public static int Main(string[] args)
    {
        try
        {
            string cmd = args.Length > 0 ? args[0].ToLowerInvariant() : "";
            SetProcessDPIAware();
            if (cmd == "info") return Info();
            if (cmd == "secoes" && args.Length >= 2)
                return Secoes.Aplicar(args[1], Array.IndexOf(args, "--esperar") >= 0, Array.IndexOf(args, "--sem-papel") < 0);
            if (cmd == "listar") return Listar();
            if (cmd == "salvar" && args.Length >= 2) return Salvar(args[1]);
            if (cmd == "restaurar" && args.Length >= 2)
                return Restaurar(args[1], Array.IndexOf(args, "--esperar") >= 0);
            Console.WriteLine("Uso: icones listar | salvar <arquivo> | restaurar <arquivo> [--esperar]");
            return 1;
        }
        catch (Exception e)
        {
            Log("ERRO: " + e.Message);
            return 2;
        }
    }
}
