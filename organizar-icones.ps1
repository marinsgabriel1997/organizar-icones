<#
Organizar ícones da área de trabalho em seções.

  organizar-icones.ps1                 arruma agora (põe cada ícone na sua seção e refaz o papel de parede)
  organizar-icones.ps1 -Grade          mostra a grade numerada no papel de parede e abre a lista de nomes dos ícones
  organizar-icones.ps1 -Instalar       cria os atalhos "Arrumar área de trabalho" e "Mostrar grade" e liga na inicialização
  organizar-icones.ps1 -Desinstalar    tira os atalhos e a inicialização e volta o papel de parede original

A configuração fica em secoes.txt, na mesma pasta. O que acontece fica em organizar-icones.log.
Projeto: https://github.com/marinsgabriel1997/organizar-icones
#>
param(
    [switch]$Grade,
    [switch]$Instalar,
    [switch]$Desinstalar,
    [switch]$Esperar    # usado na inicialização: espera a área de trabalho carregar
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
                string secoes = Path.Combine(pasta, "secoes.txt");
                if (!File.Exists(secoes)) throw new Exception("não achei " + secoes);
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

    class Secao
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

    public static int Aplicar(string arquivo, bool esperar, bool comPapel, bool soGrade = false)
    {
        string pasta = Path.GetDirectoryName(Path.GetFullPath(arquivo));
        var secoes = new List<Secao>();
        string papelBase = null;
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
            if (atual == null) throw new Exception("secoes.txt linha " + nLinha + ": falta o [Nome da seção] antes");
            if (chave == "largura") atual.Larg = Numero(valor, nLinha);
            else if (chave == "altura") atual.Alt = Numero(valor, nLinha) + 1; // + a faixa do título
            else if (chave == "coluna") atual.Col = Numero(valor, nLinha) - 1;
            else if (chave == "linha") atual.Lin = Numero(valor, nLinha) - 1;
            else if (chave == "regra") atual.Regras.Add(valor);
            else throw new Exception("secoes.txt linha " + nLinha + ": não conheço '" + chave + "' (use largura, altura, coluna, linha ou regra)");
        }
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
        foreach (var s in secoes)
            if (s.Col + s.Larg > colunas || s.Lin + s.Alt > linhas)
                Programa.Log("Aviso: a seção [" + s.Nome + "] sai da tela, que tem " + colunas + " colunas e " + linhas + " linhas"
                    + " (a seção vai até a coluna " + (s.Col + s.Larg) + " e a linha " + (s.Lin + s.Alt) + ").");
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
                + "Para voltar ao normal, clique em \"Arrumar área de trabalho\".");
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

        Programa.Log("Seções aplicadas: " + pidls.Count + " ícones posicionados."
            + (semSecao.Count > 0 ? " Sem seção (ficaram onde estavam): " + string.Join(", ", semSecao.Select(i => i.Nome)) + "." : "")
            + (naoCouberam.Count > 0 ? " Não couberam: " + string.Join(", ", naoCouberam) + "." : ""));

        if (comPapel) GerarPapel(secoes, pasta, papelBase, sx, sy, trab, 0, 0);
        return 0;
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
}
'@
Add-Type -TypeDefinition $codigo -ReferencedAssemblies System.Drawing

$desktop = [Environment]::GetFolderPath('Desktop')
$inicializar = [Environment]::GetFolderPath('Startup')
$atalhoArrumar = Join-Path $desktop 'Arrumar área de trabalho.lnk'
$atalhoGrade = Join-Path $desktop 'Mostrar grade.lnk'
$atalhoInicio = Join-Path $inicializar 'Organizar icones da area de trabalho.lnk'
$papelOriginal = Join-Path $pasta 'papel-de-parede-original.jpg'

function Novo-Atalho([string]$caminho, [string]$parametros, [string]$descricao, [string]$icone) {
    $ws = New-Object -ComObject WScript.Shell
    $lnk = $ws.CreateShortcut($caminho)
    $lnk.TargetPath = $powershell
    $lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" $parametros".Trim()
    $lnk.WorkingDirectory = $pasta
    $lnk.Description = $descricao
    $lnk.IconLocation = $icone
    $lnk.WindowStyle = 7   # minimizado, para não aparecer janela
    $lnk.Save()
    Write-Host "Atalho criado: $caminho"
}

if ($Instalar) {
    $secoes = Join-Path $pasta 'secoes.txt'
    if (-not (Test-Path $secoes)) {
        Copy-Item (Join-Path $pasta 'secoes.exemplo.txt') $secoes
        Write-Host "Configuração criada a partir do exemplo: $secoes"
    }
    # guarda uma cópia do papel de parede atual, que vira o fundo dos painéis
    $atual = Join-Path $env:APPDATA 'Microsoft\Windows\Themes\TranscodedWallpaper'
    if (-not (Test-Path $papelOriginal) -and (Test-Path $atual)) {
        Copy-Item $atual $papelOriginal
        Write-Host "Papel de parede atual guardado: $papelOriginal"
    }
    Novo-Atalho $atalhoArrumar '' 'Organiza os ícones da área de trabalho em seções agora' "$env:SystemRoot\System32\shell32.dll,34"
    Novo-Atalho $atalhoGrade '-Grade' 'Mostra a grade numerada e a lista de nomes, para configurar as seções' "$env:SystemRoot\System32\shell32.dll,22"
    Novo-Atalho $atalhoInicio '-Esperar' 'Organiza os ícones da área de trabalho a cada login' "$env:SystemRoot\System32\shell32.dll,34"
    Start-Sleep -Seconds 2   # dá tempo do Explorer mostrar os atalhos novos
    exit [OrganizarIcones.Programa]::Executar($pasta, 'arrumar', $false)
}

if ($Desinstalar) {
    foreach ($a in @($atalhoArrumar, $atalhoGrade, $atalhoInicio)) {
        if (Test-Path -LiteralPath $a) { Remove-Item -LiteralPath $a; Write-Host "Removido: $a" }
    }
    if (Test-Path $papelOriginal) {
        [void][OrganizarIcones.Programa]::TrocarPapel($papelOriginal)
        Write-Host "Papel de parede original de volta."
    }
    Write-Host "Pronto. Os ícones ficam onde estão; a pasta do projeto pode ser apagada."
    exit 0
}

$comando = if ($Grade) { 'grade' } else { 'arrumar' }
exit [OrganizarIcones.Programa]::Executar($pasta, $comando, [bool]$Esperar)
