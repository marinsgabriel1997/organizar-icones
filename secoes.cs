// Seções da área de trabalho: cada ícone vai para a seção cuja regra casa com o nome dele,
// e o papel de parede ganha um painel com o título de cada seção.
//
// Formato do secoes.txt:
//   papel = C:\caminho\da\imagem.jpg        (imagem de fundo; opcional)
//   [Nome da seção]
//   area = coluna linha largura altura      (em células da grade; a 1ª linha é a do título)
//   regra = Steam.lnk                       (nome exato ou com * e ?; uma por linha)
// Nome exato ganha de curinga. Entre curingas, vale a primeira seção do arquivo.
// Dentro da seção, os ícones seguem a ordem das regras e depois o nome.

using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

public static class Secoes
{
    const uint SVSI_POSITIONITEM = 0x80;
    const uint FWF_AUTOARRANGE = 0x1;

    class Secao
    {
        public string Nome;
        public int Col, Lin, Larg, Alt;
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

    public static int Aplicar(string arquivo, bool esperar, bool comPapel)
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
            string chave = linha.Substring(0, igual).Trim().ToLowerInvariant();
            string valor = linha.Substring(igual + 1).Trim();
            if (chave == "papel") { papelBase = valor; continue; }
            if (atual == null) throw new Exception("secoes.txt linha " + nLinha + ": falta o [Nome da seção] antes");
            if (chave == "area")
            {
                var n = valor.Split(new[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries).Select(int.Parse).ToArray();
                if (n.Length != 4) throw new Exception("secoes.txt linha " + nLinha + ": area = coluna linha largura altura");
                atual.Col = n[0]; atual.Lin = n[1]; atual.Larg = n[2]; atual.Alt = n[3];
            }
            else if (chave == "regra") atual.Regras.Add(valor);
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
            if (s.Col < 0 || s.Lin < 0 || s.Col + s.Larg > colunas || s.Lin + s.Alt > linhas || s.Alt < 2 || s.Larg < 1)
                Programa.Log("Aviso: seção '" + s.Nome + "' sai da grade (" + colunas + " colunas x " + linhas + " linhas).");

        // distribui: nome exato primeiro, depois curingas na ordem do arquivo
        var semSecao = new List<Programa.Icone>();
        foreach (var ic in icones)
        {
            Secao dona = secoes.FirstOrDefault(s => s.Regras.Any(r => r.IndexOfAny(new[] { '*', '?' }) < 0 && Casa(ic.Nome, r)))
                      ?? secoes.FirstOrDefault(s => s.Regras.Any(r => Casa(ic.Nome, r)));
            if (dona == null) semSecao.Add(ic); else dona.Icones.Add(ic);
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

        if (comPapel) GerarPapel(secoes, pasta, papelBase, sx, sy, trab);
        return 0;
    }

    static void GerarPapel(List<Secao> secoes, string pasta, string papelBase, int sx, int sy, Programa.RETANGULO trab)
    {
        int W = GetSystemMetrics(0), H = GetSystemMetrics(1);
        string saida = Path.Combine(pasta, "papel-de-parede-com-secoes.jpg");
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
