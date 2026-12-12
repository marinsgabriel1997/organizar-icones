# Grava o vídeo tutorial: ícones bagunçados -> abre o programa -> desenha as seções -> arrasta ícones
# para os painéis -> "Gravar posição dos ícones" -> bagunça alguns -> "Arrumar agora".
# O mouse anda sozinho. No fim, devolve a configuração e a arrumação que existiam antes.
# Para parar a qualquer momento: aperte Ctrl+Shift+X.
# Progresso: video\gravacao.log   Vídeo bruto: video\gravacao-bruta.mkv
param([switch]$SemGravar)
$ErrorActionPreference = 'Stop'
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$pastaVideo = Join-Path $raiz 'video'
New-Item -ItemType Directory -Force $pastaVideo | Out-Null
$log = Join-Path $pastaVideo 'gravacao.log'
Set-Content $log '' -Encoding UTF8
$relogio = New-Object Diagnostics.Stopwatch
$legendas = New-Object System.Collections.ArrayList
# Falas do tutorial: uma por linha em narracao-tutorial.txt. Cada fala vira legenda e, se houver,
# o áudio video\audio\fala-NN.wav. A próxima fala só começa quando a anterior terminou.
$falas = @(Get-Content (Join-Path $PSScriptRoot 'narracao-tutorial.txt') -Encoding UTF8 | Where-Object { $_.Trim() })
$arqDuracoes = Join-Path $PSScriptRoot '..\video\audio\duracoes.txt'
$duracoes = if (Test-Path $arqDuracoes) { @(Get-Content $arqDuracoes | ForEach-Object { [double]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) }) } else { @($falas | ForEach-Object { 0.4 + $_.Length / 15.0 }) }
$falaFim = 0.0
$destaque = $null
$trechosCortados = New-Object System.Collections.ArrayList
# tempo no vídeo final, depois de tirar os trechos cortados
function NoFinal($s) {
    $menos = 0.0
    foreach ($c in $trechosCortados) { if ($s -ge $c[1]) { $menos += $c[1] - $c[0] } elseif ($s -gt $c[0]) { $menos += $s - $c[0] } }
    $s - $menos
}
function Fala($n) {
    while ($relogio.Elapsed.TotalSeconds -lt $script:falaFim) { [Mao]::Esperar(40) }
    if ($n -eq 0) { return }
    $agora = $relogio.Elapsed.TotalSeconds
    [void]$legendas.Add(@($agora, $falas[$n - 1], $n))
    $script:falaFim = $agora + $duracoes[$n - 1] + 0.25
    Anotar "Fala $($n): $($falas[$n - 1])"
}
function Anotar($t) { $l = (Get-Date -Format 'HH:mm:ss') + '  ' + $t; Add-Content $log $l -Encoding UTF8; Write-Host $l }

# --- carrega o código do programa e um "mão" para mexer o mouse ---
$script = Join-Path $raiz 'organizar-icones.ps1'
$texto = [IO.File]::ReadAllText($script, [Text.Encoding]::UTF8)
$ini = $texto.IndexOf("`$codigo = @'") ; $ini = $texto.IndexOf("`n", $ini) + 1
$fim = $texto.IndexOf("`n'@", $ini)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$bagunca = @'
public static class Bagunca
{
    // Espalha os icones em celulas sorteadas, para o comeco do video.
    public static void Espalhar(int coluna0, int colunas, int linhas, int sx, int sy, int semente)
    {
        var visao = OrganizarIcones.Programa.PegarVisaoDaAreaDeTrabalho();
        var lista = OrganizarIcones.Programa.LerIcones(visao);
        var celulas = new System.Collections.Generic.List<int>();
        for (int i = 0; i < colunas * linhas; i++) celulas.Add(i);
        var rnd = new System.Random(semente);
        for (int i = celulas.Count - 1; i > 0; i--) { int j = rnd.Next(i + 1); int a = celulas[i]; celulas[i] = celulas[j]; celulas[j] = a; }
        var pidls = new System.IntPtr[lista.Count]; var pts = new OrganizarIcones.PONTO[lista.Count];
        for (int i = 0; i < lista.Count; i++)
        {
            pidls[i] = lista[i].Pidl;
            pts[i] = new OrganizarIcones.PONTO { x = 17 + (coluna0 + celulas[i] % colunas) * sx, y = 2 + (celulas[i] / colunas) * sy };
        }
        for (int k = 0; k < 2; k++) { visao.SelectAndPositionItems((uint)pidls.Length, pidls, pts, 0x80); System.Threading.Thread.Sleep(150); }
        OrganizarIcones.Programa.LiberarPidls(lista);
    }
}
'@
Add-Type -TypeDefinition ($texto.Substring($ini, $fim - $ini) + $bagunca) -ReferencedAssemblies System.Drawing, System.Windows.Forms
Add-Type -TypeDefinition @'
using System; using System.Threading; using System.Runtime.InteropServices;
public static class Mao
{
    [StructLayout(LayoutKind.Sequential)] public struct P { public int X, Y; }
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out P p);
    [DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref P p);
    const uint ESQ_DESCE = 2, ESQ_SOBE = 4, DIR_DESCE = 8, DIR_SOBE = 16;
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int tecla);
    public static void Checar()
    {
        // Ctrl + Shift + X
        if ((GetAsyncKeyState(0x11) & 0x8000) != 0 && (GetAsyncKeyState(0x10) & 0x8000) != 0 && (GetAsyncKeyState(0x58) & 0x8000) != 0)
        {
            mouse_event(ESQ_SOBE, 0, 0, 0, IntPtr.Zero);
            throw new Exception("PARADO: Ctrl+Shift+X apertado.");
        }
    }
    public static void Esperar(int ms) { for (int i = 0; i < ms; i += 40) { Checar(); Thread.Sleep(40); } }
    public static double Ritmo = 0.4;
    public static void Ir(int x, int y, int ms)
    {
        ms = (int)(ms * Ritmo);
        P a; GetCursorPos(out a);
        int passos = Math.Max(8, ms / 12);
        for (int i = 1; i <= passos; i++)
        {
            double t = (double)i / passos;
            double e = t < 0.5 ? 2 * t * t : 1 - Math.Pow(-2 * t + 2, 2) / 2;
            Checar();
            SetCursorPos((int)(a.X + (x - a.X) * e), (int)(a.Y + (y - a.Y) * e));
            Thread.Sleep(ms / passos);
        }
    }
    public static void Clicar() { mouse_event(ESQ_DESCE, 0, 0, 0, IntPtr.Zero); Thread.Sleep(70); mouse_event(ESQ_SOBE, 0, 0, 0, IntPtr.Zero); }
    public static void Duplo() { Clicar(); Thread.Sleep(90); Clicar(); }
    public static void Direito() { mouse_event(DIR_DESCE, 0, 0, 0, IntPtr.Zero); Thread.Sleep(70); mouse_event(DIR_SOBE, 0, 0, 0, IntPtr.Zero); }
    public static void Rapido(int x1, int y1, int x2, int y2)
    {
        double r = Ritmo; Ritmo = 1;
        Ir(x1, y1, 110); Thread.Sleep(25);
        mouse_event(ESQ_DESCE, 0, 0, 0, IntPtr.Zero); Thread.Sleep(45);
        P a; GetCursorPos(out a);
        for (int i = 1; i <= 4; i++) { SetCursorPos(a.X + i * 4, a.Y + i * 3); Thread.Sleep(8); }
        Ir(x2, y2, 150); Thread.Sleep(35);
        mouse_event(ESQ_SOBE, 0, 0, 0, IntPtr.Zero); Thread.Sleep(50);
        Ritmo = r;
    }
    public static void Arrastar(int x1, int y1, int x2, int y2, int ms)
    {
        Ir(x1, y1, 450); Thread.Sleep(60);
        mouse_event(ESQ_DESCE, 0, 0, 0, IntPtr.Zero); Thread.Sleep(80);
        P a; GetCursorPos(out a);
        for (int i = 1; i <= 6; i++) { SetCursorPos(a.X + i * 3, a.Y + i * 2); Thread.Sleep(12); }
        Ir(x2, y2, ms); Thread.Sleep(90);
        mouse_event(ESQ_SOBE, 0, 0, 0, IntPtr.Zero); Thread.Sleep(120);
    }
}
'@
$P = [OrganizarIcones.Programa]
$P::Script = $script
$P::Pasta = $raiz
$P::AtivarDpi()
$esc = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero).DpiX / 96
function S($v) { [int]($v * $esc) }
$g = [OrganizarIcones.Secoes]::MedirGrade()
Anotar "Grade: $($g.Colunas) x $($g.Linhas), célula $($g.Sx) x $($g.Sy), escala $esc"

function Icones { $P::IconesNaTela() }
function Achar($padrao) { Icones | Where-Object { $_.Nome -like $padrao } | Select-Object -First 1 }
# centro da célula (coluna, linha) da grade, em pixels de tela
function CX($c) { $g.Esq + $c * $g.Sx + [int]($g.Sx / 2) }
function CY($l) { $g.Topo + $l * $g.Sy + [int]($g.Sy / 2) }

# --- 1. guarda como está agora ---
$backup = Join-Path $pastaVideo 'antes-do-video'
New-Item -ItemType Directory -Force $backup | Out-Null
$secoes = [OrganizarIcones.Perfis]::ArquivoAtual($raiz)
if (-not $secoes) { throw 'Esta tela não tem perfil; abra o programa e crie um antes de gravar.' }
Copy-Item $secoes (Join-Path $backup 'secoes.txt') -Force
$antes = Icones
$antes | ForEach-Object { "$($_.X)`t$($_.Y)`t$($_.Nome)" } | Set-Content (Join-Path $backup 'posicoes.txt') -Encoding UTF8
Anotar "Guardado: secoes.txt e posição de $($antes.Count) ícones em $backup"

$ffmpeg = $null; $interrompido = $false; $rnd2 = New-Object Random 3
$papelReal = $null
$secoesReais = [OrganizarIcones.Secoes]::LerConfig((Join-Path $backup 'secoes.txt'), [ref]$papelReal)
try {
    # --- 2. começa do zero: sem seções, papel original, ícones espalhados ---
    Set-Content $secoes 'papel = papel-de-parede-original.jpg' -Encoding UTF8
    $P::TrocarPapel((Join-Path $raiz 'papel-de-parede-original.jpg'))
    $shell = New-Object -ComObject Shell.Application
    $shell.MinimizeAll()
    Start-Sleep 1
    [Bagunca]::Espalhar(11, 20, $g.Linhas, $g.Sx, $g.Sy, 7)
    Anotar 'Ícones espalhados, sem seções.'
    [Mao]::Ir(3500, 1900, 300)
    Start-Sleep 1

    # --- 3. grava ---
    if (-not $SemGravar) {
        $info = New-Object Diagnostics.ProcessStartInfo 'ffmpeg'
        $info.Arguments = '-y -loglevel error -f gdigrab -framerate 30 -draw_mouse 1 -i desktop -vf scale=1920:-2 -c:v libx264 -preset ultrafast -crf 16 "' + (Join-Path $pastaVideo 'gravacao-bruta.mkv') + '"'
        $info.UseShellExecute = $false; $info.RedirectStandardInput = $true; $info.CreateNoWindow = $true
        $ffmpeg = [Diagnostics.Process]::Start($info)
        Anotar 'Gravando.'
    }
    $relogio.Start()
    [Mao]::Esperar(800)
    Fala 1   # bagunça
    Fala 2   # abra o programa

    # --- 4. abre o programa pelo atalho ---
    $atalho = Achar 'Organizar ícones*'
    $script:destaque = @($relogio.Elapsed.TotalSeconds, ($atalho.X + [int]($g.Sx / 2)), ($atalho.Y + (S 26)))
    [Mao]::Esperar(1800)
    [Mao]::Ir($atalho.X + [int]($g.Sx / 2), $atalho.Y + (S 30), 1200); [Mao]::Esperar(200)
    [Mao]::Duplo()
    $janela = $null
    $esperaIni = $relogio.Elapsed.TotalSeconds
    for ($t = 0; $t -lt 225 -and -not $janela; $t++) {
        [Mao]::Esperar(400)
        $janela = Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq 'Organizar ícones' } | Select-Object -First 1
    }
    if (-not $janela) { throw 'A janela do programa não abriu.' }
    $esperaFim = $relogio.Elapsed.TotalSeconds
    # demora para abrir: o trecho parado sai do vídeo
    if ($esperaFim - $esperaIni -gt 3) { [void]$trechosCortados.Add(@(($esperaIni + 1.2), ($esperaFim - 0.3))) }
    Anotar ('O programa levou ' + [math]::Round($esperaFim - $esperaIni, 1) + ' s para abrir.')
    [Mao]::Esperar(1200)
    $h = $janela.MainWindowHandle
    function Origem { $o = New-Object Mao+P; [void][Mao]::ClientToScreen($h, [ref]$o); $o }
    Fala 3   # arraste a janela
    $o = Origem
    [Mao]::Arrastar($o.X + (S 300), $o.Y - (S 16), 3840 - (S 560) - 120 + (S 300), 260 - (S 16), 900)
    $o = Origem
    function Cartao($i) { [Mao]::Ir($o.X + (S 280), $o.Y + (S (254 + 96 * $i)), 900); [Mao]::Esperar(200); [Mao]::Clicar() }
    Anotar 'Programa aberto.'
    Fala 4   # perfil desta tela
    [Mao]::Ir($o.X + (S 280), $o.Y + (S 150), 900)

    # --- 5. Editar seções: desenha as mesmas seções do secoes.txt de verdade ---
    Fala 5   # clique em Editar seções
    Cartao 1
    [Mao]::Esperar(2500)
    Fala 6   # a tela vira uma grade
    $n = 7
    foreach ($s in $secoesReais) {
        Fala $n; $n++
        [Mao]::Arrastar((CX $s.Col), (CY $s.Lin), (CX ($s.Col + $s.Larg - 1)), (CY ($s.Lin + $s.Alt - 1)), 900)
        [Mao]::Esperar(350)
        foreach ($ch in $s.Nome.ToCharArray()) { [Windows.Forms.SendKeys]::SendWait([string]$ch); [Mao]::Esperar(40) }
        [Mao]::Esperar(200)
        [Windows.Forms.SendKeys]::SendWait('{ENTER}')
        [Mao]::Esperar(250)
        Anotar "Seção desenhada: $($s.Nome)"
    }
    # Salvar seções
    Fala 14
    $larguraEd = $g.Colunas * $g.Sx; $lb = S 900
    $barraDir = $g.Esq + [int](($larguraEd - $lb) / 2) + $lb
    [Mao]::Ir($barraDir - (S 12) - (S 75), $g.Topo + (S 48), 1100); [Mao]::Esperar(250)
    [Mao]::Clicar()
    Anotar 'Seções salvas.'
    [Mao]::Esperar(1500)
    Fala 15  # painéis no papel de parede

    # --- 6. arrasta cada ícone para o lugar que ele tem na arrumação de verdade ---
    Fala 16
    $alvos = Get-Content (Join-Path $backup 'posicoes.txt') -Encoding UTF8 | ForEach-Object {
        $partes = $_ -split "`t", 3; [pscustomobject]@{ X = [int]$partes[0]; Y = [int]$partes[1]; Nome = $partes[2] } } |
        Sort-Object { [math]::Round($_.Y / $g.Sy) }, X
    $agora = @{}; foreach ($ic in (Icones)) { $agora[$ic.Nome] = $ic }
    $movidos = @()
    foreach ($a in $alvos) {
        $ic = $agora[$a.Nome]
        if (-not $ic) { continue }
        if ([math]::Abs($ic.X - $a.X) -lt 10 -and [math]::Abs($ic.Y - $a.Y) -lt 10) { continue }
        [Mao]::Rapido($ic.X + [int]($g.Sx / 2), $ic.Y + (S 30), $a.X + [int]($g.Sx / 2), $a.Y + (S 30))
        $movidos += $a
    }
    Anotar "Arrastados: $($movidos.Count) ícones."
    [Mao]::Esperar(400)

    # --- 7. Gravar posição dos ícones ---
    Fala 17
    Cartao 2
    [Mao]::Esperar(2500)
    Fala 18

    # --- 7b. marca a seção que recebe os ícones novos (no editor, depois de gravar) ---
    Fala 19
    Fala 20
    Cartao 1
    [Mao]::Esperar(2500)
    Fala 21
    $rec = $secoesReais | Where-Object { $_.Regras -contains '*' } | Select-Object -First 1
    if (-not $rec) { $rec = $secoesReais[$secoesReais.Count - 1] }
    [Mao]::Ir((CX ($rec.Col + [int]($rec.Larg / 2))), (CY ($rec.Lin + 1)), 900); [Mao]::Esperar(300)
    [Mao]::Direito(); [Mao]::Esperar(700)
    foreach ($k in '{DOWN}', '{DOWN}') { [Windows.Forms.SendKeys]::SendWait($k); [Mao]::Esperar(300) }
    [Mao]::Esperar(400)
    [Windows.Forms.SendKeys]::SendWait('{ENTER}')
    [Mao]::Esperar(600)
    Fala 22
    [Mao]::Ir($barraDir - (S 12) - (S 75), $g.Topo + (S 48), 1100); [Mao]::Esperar(250)
    [Mao]::Clicar()
    [Mao]::Esperar(2000)

    # --- 8. bagunça alguns e manda arrumar ---
    Fala 23
    $zona = @(@(14, 3), @(18, 6), @(15, 10), @(21, 4), @(24, 12), @(19, 14), @(26, 8))
    $escolhidos = $movidos | Sort-Object { $rnd2.Next() } | Select-Object -First $zona.Count
    $i = 0
    foreach ($a in $escolhidos) {
        $ic = Icones | Where-Object { $_.Nome -eq $a.Nome } | Select-Object -First 1
        [Mao]::Arrastar($ic.X + [int]($g.Sx / 2), $ic.Y + (S 30), (CX $zona[$i][0]), (CY $zona[$i][1]), 500)
        $i++
    }
    [Mao]::Esperar(300)
    Fala 24
    Cartao 0
    [Mao]::Esperar(2500)
    Fala 25
    [Mao]::Ir($o.X + (S 470), $o.Y + (S (254 + 96 * 3)), 900)
    Fala 26
    [Mao]::Ir($o.X + (S 470), $o.Y + (S (254 + 96 * 4)), 700)
    Fala 0   # espera a última fala terminar
    [Mao]::Esperar(1500)
}
catch { Anotar ('ERRO: ' + $_.Exception.Message); $interrompido = $true }
finally {
    if ($ffmpeg) {
        $fimVideo = $relogio.Elapsed.TotalSeconds
        $ffmpeg.StandardInput.Write('q'); $ffmpeg.WaitForExit(30000) | Out-Null; Anotar 'Gravação parada.'
      if (-not $interrompido) {
        # legendas no formato ASS, queimadas no vídeo final
        function Tempo($s) { $ts = [TimeSpan]::FromSeconds((NoFinal $s)); '{0}:{1:00}:{2:00}.{3:00}' -f $ts.Hours, $ts.Minutes, $ts.Seconds, [int]($ts.Milliseconds / 10) }
        $ass = @('[Script Info]', 'ScriptType: v4.00+', 'PlayResX: 1920', 'PlayResY: 1080', '',
            '[V4+ Styles]',
            'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding',
            'Style: Legenda,Segoe UI Semibold,40,&H00FFFFFF,&H00FFFFFF,&H40261D17,&H40261D17,0,0,0,0,100,100,0,0,3,18,0,2,120,120,110,1',
            'Style: Anel,Arial,20,&H00FFFFFF,&H00FFFFFF,&H00FF8D5C,&H00000000,0,0,0,0,100,100,0,0,1,4,0,5,0,0,0,1', '',
            '[Events]', 'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text')
        for ($k = 0; $k -lt $legendas.Count; $k++) {
            $ini2 = $legendas[$k][0]; $fim2 = if ($k + 1 -lt $legendas.Count) { $legendas[$k + 1][0] } else { $fimVideo }
            $ass += 'Dialogue: 0,' + (Tempo $ini2) + ',' + (Tempo $fim2) + ',Legenda,,0,0,0,,' + $legendas[$k][1]
        }
        if ($destaque) {
            $r = 40; $k = [int]($r * 0.55)
            $anel = "m 0 -$r b $k -$r $r -$k $r 0 b $r $k $k $r 0 $r b -$k $r -$r $k -$r 0 b -$r -$k -$k -$r 0 -$r"
            $cx = [int]($destaque[1] / 2); $cy = [int]($destaque[2] / 2)
            for ($q = 0; $q -lt 4; $q++) {
                $t0 = $destaque[0] + 0.1 + $q * 0.55
                $ass += 'Dialogue: 1,' + (Tempo $t0) + ',' + (Tempo ($t0 + 0.9)) + ',Anel,,0,0,0,,{\an5\pos(' + $cx + ',' + $cy + ')\bord5\shad0\1a&HFF&\3c&HFF8D5C&\3a&H00&\fscx60\fscy60\t(0,900,\fscx170\fscy170\3a&HFF&)\p1}' + $anel + '{\p0}'
            }
            $ass += 'Dialogue: 1,' + (Tempo ($destaque[0] + 0.1)) + ',' + (Tempo ($destaque[0] + 2.6)) + ',Anel,,0,0,0,,{\an5\pos(' + $cx + ',' + $cy + ')\bord4\shad0\1a&HFF&\3c&HFF8D5C&\3a&H30&\fad(200,300)\p1}' + $anel + '{\p0}'
        }
        [IO.File]::WriteAllText((Join-Path $pastaVideo 'legendas.ass'), ($ass -join "`r`n"), (New-Object Text.UTF8Encoding $false))
        Anotar 'Juntando as legendas ao vídeo...'
        $filtroVideo = 'subtitles=legendas.ass'
        if ($trechosCortados.Count -gt 0) {
            $partes = $trechosCortados | ForEach-Object { 'between(t\,{0}\,{1})' -f ([string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:0.000}', $_[0])), ([string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:0.000}', $_[1])) }
            $filtroVideo = "select='not(" + ($partes -join '+') + ")',setpts=N/(30*TB)," + $filtroVideo
        }
        Push-Location $pastaVideo
        # áudio da narração: cada video\audio\fala-NN.wav entra no momento da sua legenda
        $entradas = @('-i', 'gravacao-bruta.mkv'); $filtros = @(); $rotulos = ''; $k = 0
        foreach ($l in $legendas) {
            $wav = Join-Path $pastaVideo ('audio\fala-{0:00}.wav' -f $l[2])
            if (-not (Test-Path $wav)) { continue }
            $k++; $ms = [int]((NoFinal $l[0]) * 1000)
            $entradas += @('-i', $wav); $filtros += "[$($k):a]adelay=$($ms):all=1[a$k]"; $rotulos += "[a$k]"
        }
        if ($k -gt 0) {
            $filtro = ($filtros -join ';') + ";$($rotulos)amix=inputs=$($k):normalize=0[audio]"
            & ffmpeg -y -loglevel error @entradas -filter_complex $filtro -map 0:v -map '[audio]' -vf $filtroVideo -c:v libx264 -preset slow -crf 24 -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart tutorial-organizar-icones.mp4
        } else {
            & ffmpeg -y -loglevel error -i gravacao-bruta.mkv -vf $filtroVideo -c:v libx264 -preset slow -crf 24 -pix_fmt yuv420p -movflags +faststart tutorial-organizar-icones.mp4
        }
        Pop-Location
        Anotar ('Vídeo final: ' + (Join-Path $pastaVideo 'tutorial-organizar-icones.mp4'))
      }
    }
    # --- 9. devolve como estava ---
    Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq 'Organizar ícones' } | ForEach-Object { $_.CloseMainWindow() | Out-Null }
    Copy-Item (Join-Path $backup 'secoes.txt') $secoes -Force
    Anotar ($P::ArrumarAgora($raiz))
    try { (New-Object -ComObject Shell.Application).UndoMinimizeALL() } catch { }
    Anotar 'Fim: configuração e arrumação de antes devolvidas.'
}
