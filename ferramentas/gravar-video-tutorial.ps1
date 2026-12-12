# Grava o vídeo tutorial: ícones bagunçados -> abre o programa -> desenha as seções -> arrasta ícones
# para os painéis -> "Gravar posição dos ícones" -> bagunça alguns -> "Arrumar agora".
# O mouse anda sozinho. No fim, devolve a configuração e a arrumação que existiam antes.
# Para parar a qualquer momento: aperte Ctrl+Shift+X.
# Progresso: video\gravacao.log   Vídeo bruto: video\gravacao-bruta.mkv
param([switch]$SemGravar, [switch]$SoMontar)
$ErrorActionPreference = 'Stop'
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$pastaVideo = Join-Path $raiz 'video'
New-Item -ItemType Directory -Force $pastaVideo | Out-Null
$log = Join-Path $pastaVideo 'gravacao.log'
if (-not $SoMontar) { Set-Content $log '' -Encoding UTF8 }
$legendas = New-Object System.Collections.ArrayList
# Falas do tutorial: uma por linha em narracao-tutorial.txt. Cada fala vira legenda e, se houver,
# o áudio video\audio\fala-NN.wav. A próxima fala só começa quando a anterior terminou.
$falas = @(Get-Content (Join-Path $PSScriptRoot 'narracao-tutorial.txt') -Encoding UTF8 | Where-Object { $_.Trim() })
$arqDuracoes = Join-Path $PSScriptRoot '..\video\audio\duracoes.txt'
$duracoes = if (Test-Path $arqDuracoes) { @(Get-Content $arqDuracoes | ForEach-Object { [double]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) }) } else { @($falas | ForEach-Object { 0.4 + $_.Length / 15.0 }) }
$falaFim = 0.0
$destaque = $null
# trechos do vídeo com outra velocidade: @(início, fim, fator) no relógio do roteiro; fator 0 = corta
$trechos = New-Object System.Collections.ArrayList
$atraso = 0.0
# tempo no vídeo final: desconta o atraso do início da gravação e os trechos acelerados/cortados
function NoFinal($s) {
    $menos = 0.0
    foreach ($c in $trechos) {
        $fim = [math]::Min($s, $c[1])
        if ($fim -le $c[0]) { continue }
        $dentro = $fim - $c[0]
        $menos += $(if ($c[2] -eq 0) { $dentro } else { $dentro - $dentro / $c[2] })
    }
    [math]::Max(0.0, $s - $menos - $atraso)
}
function Fala($n) {
    while ([Gravador]::Relogio.Elapsed.TotalSeconds -lt $script:falaFim) { [Mao]::Esperar(40) }
    if ($n -eq 0) { return }
    $agora = [Gravador]::Relogio.Elapsed.TotalSeconds
    [void]$legendas.Add(@($agora, $falas[$n - 1], $n))
    $script:falaFim = $agora + $duracoes[$n - 1] + 0.25
    Anotar "Fala $($n): $($falas[$n - 1])"
}
function Anotar($t) { $l = (Get-Date -Format 'HH:mm:ss') + '  ' + $t; Add-Content $log $l -Encoding UTF8; Write-Host $l }

# monta o vídeo final, um clipe por fala: cada clipe começa junto com a sua fala e dura o áudio dela.
# Ação mais curta que a fala: o último quadro fica parado. Ação mais longa: acelera até 1,5x (até 8x se passar de 10 s).
function Montar {
    function Num($x) { [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:0.000}', [double]$x) }
    # clipes: @(início no relógio, fim no relógio, velocidade, sobra parada, início no vídeo final)
    $clipes = New-Object System.Collections.ArrayList
    $saida = 0.0
    $primeira = [double]$legendas[0][0]
    [void]$clipes.Add(@([double]$atraso, $primeira, 1.0, 0.0, 0.0)); $saida = $primeira - $atraso
    for ($k = 0; $k -lt $legendas.Count; $k++) {
        $a = [double]$legendas[$k][0]
        $b = if ($k + 1 -lt $legendas.Count) { [double]$legendas[$k + 1][0] } else { [double]$fimVideo }
        $alvo = [double]$duracoes[[int]$legendas[$k][2] - 1] + 0.4
        $dur = $b - $a
        $vel = 1.0; $sobra = 0.0
        # ação longa (arrastar os ícones) acelera até 8x; as outras no máximo 1,5x, para o mouse não parecer apressado
        if ($dur -gt $alvo) { $vel = [math]::Min($(if ($dur -gt 10) { 8.0 } else { 1.5 }), $dur / $alvo) } else { $sobra = $alvo - $dur }
        [void]$clipes.Add(@($a, $b, $vel, $sobra, $saida))
        $saida += $dur / $vel + $sobra
    }
    # relógio do roteiro -> tempo no vídeo final
    function NoVideo($s) {
        $s = [double]$s
        for ($i = $clipes.Count - 1; $i -ge 0; $i--) {
            $c = $clipes[$i]
            if ($s -ge $c[0]) { return $c[4] + [math]::Min($s - $c[0], $c[1] - $c[0]) / $c[2] }
        }
        0.0
    }
    function Tempo($s) { $ts = [TimeSpan]::FromSeconds([double]$s); '{0}:{1:00}:{2:00}.{3:00}' -f $ts.Hours, $ts.Minutes, $ts.Seconds, [int][math]::Floor($ts.Milliseconds / 10) }
    $ass = @('[Script Info]', 'ScriptType: v4.00+', 'PlayResX: 1920', 'PlayResY: 1080', '',
        '[V4+ Styles]',
        'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding',
        'Style: Legenda,Segoe UI Semibold,40,&H00FFFFFF,&H00FFFFFF,&H40261D17,&H40261D17,0,0,0,0,100,100,0,0,3,18,0,2,120,120,110,1',
        'Style: Anel,Arial,20,&H00FFFFFF,&H00FFFFFF,&H00FF8D5C,&H00000000,0,0,0,0,100,100,0,0,1,4,0,5,0,0,0,1', '',
        '[Events]', 'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text')
    for ($k = 0; $k -lt $legendas.Count; $k++) {
        $ini2 = $clipes[$k + 1][4]; $fim2 = if ($k + 2 -lt $clipes.Count) { $clipes[$k + 2][4] } else { $saida }
        $ass += 'Dialogue: 0,' + (Tempo $ini2) + ',' + (Tempo $fim2) + ',Legenda,,0,0,0,,' + $legendas[$k][1]
    }
    if ($destaque) {
        $r = 40; $q2 = [int]($r * 0.55)
        $anel = "m 0 -$r b $q2 -$r $r -$q2 $r 0 b $r $q2 $q2 $r 0 $r b -$q2 $r -$r $q2 -$r 0 b -$r -$q2 -$q2 -$r 0 -$r"
        $cx = [int]($destaque[1] / 2); $cy = [int]($destaque[2] / 2); $d0 = NoVideo $destaque[0]
        for ($q = 0; $q -lt 4; $q++) {
            $t0 = $d0 + 0.1 + $q * 0.55
            $ass += 'Dialogue: 1,' + (Tempo $t0) + ',' + (Tempo ($t0 + 0.9)) + ',Anel,,0,0,0,,{\an5\pos(' + $cx + ',' + $cy + ')\bord5\shad0\1a&HFF&\3c&HFF8D5C&\3a&H00&\fscx60\fscy60\t(0,900,\fscx170\fscy170\3a&HFF&)\p1}' + $anel + '{\p0}'
        }
        $ass += 'Dialogue: 1,' + (Tempo ($d0 + 0.1)) + ',' + (Tempo ($d0 + 2.6)) + ',Anel,,0,0,0,,{\an5\pos(' + $cx + ',' + $cy + ')\bord4\shad0\1a&HFF&\3c&HFF8D5C&\3a&H30&\fad(200,300)\p1}' + $anel + '{\p0}'
    }
    [IO.File]::WriteAllText((Join-Path $pastaVideo 'legendas.ass'), ($ass -join "`r`n"), (New-Object Text.UTF8Encoding $false))
    $relatorio = for ($i = 1; $i -lt $clipes.Count; $i++) { $c = $clipes[$i]; 'fala {0,2}: ação {1,5:0.0} s, velocidade {2:0.00}x, parado {3:0.0} s, começa em {4,6:0.00} s' -f $i, ($c[1] - $c[0]), $c[2], $c[3], $c[4] }
    $relatorio | Set-Content (Join-Path $pastaVideo 'clipes.txt') -Encoding UTF8
    Anotar "Juntando $($clipes.Count) clipes, legendas e narração ($([math]::Round($saida, 1)) s)..."
    $partesV = @()
    for ($i = 0; $i -lt $clipes.Count; $i++) {
        $c = $clipes[$i]
        $pad = if ($c[3] -gt 0.01) { ',tpad=stop_mode=clone:stop_duration=' + (Num $c[3]) } else { '' }
        $partesV += "[0:v]trim=start=$(Num ($c[0] - $atraso)):end=$(Num ($c[1] - $atraso)),setpts=(PTS-STARTPTS)/$(Num $c[2])$pad[v$i]"
    }
    $filtroVideo = ($partesV -join ';') + ';' + ((0..($clipes.Count - 1) | ForEach-Object { "[v$_]" }) -join '') + "concat=n=$($clipes.Count):v=1:a=0,subtitles=legendas.ass[video]"
    Push-Location $pastaVideo
    try {
        # áudio: cada video\audio\fala-NN.wav entra no começo do seu clipe
        $entradas = @('-i', 'gravacao-bruta.mkv'); $filtros = @($filtroVideo); $rotulos = ''; $n = 0
        for ($k = 0; $k -lt $legendas.Count; $k++) {
            $wav = Join-Path $pastaVideo ('audio\fala-{0:00}.wav' -f [int]$legendas[$k][2])
            if (-not (Test-Path $wav)) { continue }
            $n++; $ms = [int]($clipes[$k + 1][4] * 1000)
            $entradas += @('-i', $wav); $filtros += "[$($n):a]adelay=$($ms):all=1[a$n]"; $rotulos += "[a$n]"
        }
        $mapa = @('-map', '[video]')
        if ($n -gt 0) { $filtros += "$($rotulos)amix=inputs=$($n):normalize=0[audio]"; $mapa += @('-map', '[audio]', '-c:a', 'aac', '-b:a', '192k') }
        & ffmpeg -y -loglevel error @entradas -filter_complex ($filtros -join ';') @mapa -c:v h264_nvenc -preset p6 -cq 21 -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv -movflags +faststart -t (Num $saida) tutorial-organizar-icones.mp4
        if ($LASTEXITCODE -ne 0) { throw "ffmpeg saiu com código $LASTEXITCODE" }
    } finally { Pop-Location }
    Anotar ('Vídeo final: ' + (Join-Path $pastaVideo 'tutorial-organizar-icones.mp4'))
}
if ($SoMontar) {
    $st = Import-Clixml (Join-Path $pastaVideo 'tempos-da-gravacao.xml')
    $legendas = @($st.Legendas); $trechos = @($st.Trechos); $atraso = $st.Atraso; $fimVideo = $st.FimVideo; $destaque = $st.Destaque
    Montar; exit
}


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
    [System.Runtime.InteropServices.DllImport("shlwapi.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
    static extern int StrCmpLogicalW(string a, string b);
    // Como o "Organizar ícones automaticamente" do Windows: Lixeira primeiro, depois por nome,
    // de cima para baixo e da esquerda para a direita, a partir do canto.
    public static void Empilhar(int linhas, int sx, int sy)
    {
        var visao = OrganizarIcones.Programa.PegarVisaoDaAreaDeTrabalho();
        var lista = OrganizarIcones.Programa.LerIcones(visao);
        System.Func<string, string> chave = n => n.StartsWith("::") ? "" : System.IO.Path.GetFileNameWithoutExtension(n);
        lista.Sort((a, b) => StrCmpLogicalW(chave(a.Nome), chave(b.Nome)));
        var pidls = new System.IntPtr[lista.Count]; var pts = new OrganizarIcones.PONTO[lista.Count];
        for (int i = 0; i < lista.Count; i++)
        {
            pidls[i] = lista[i].Pidl;
            pts[i] = new OrganizarIcones.PONTO { x = 17 + (i / linhas) * sx, y = 2 + (i % linhas) * sy };
        }
        for (int k = 0; k < 2; k++) { visao.SelectAndPositionItems((uint)pidls.Length, pidls, pts, 0x80); System.Threading.Thread.Sleep(150); }
        OrganizarIcones.Programa.LiberarPidls(lista);
    }
}
'@
Add-Type -TypeDefinition ($texto.Substring($ini, $fim - $ini) + $bagunca) -ReferencedAssemblies System.Drawing, System.Windows.Forms
Add-Type -TypeDefinition @'
using System; using System.Threading; using System.Runtime.InteropServices;
public static class Gravador
{
    // Relógio do roteiro e amostras (relógio, tempo do vídeo) que o ffmpeg informa em -progress.
    public static System.Diagnostics.Stopwatch Relogio = new System.Diagnostics.Stopwatch();
    public static System.Collections.Generic.List<double> Diferencas = new System.Collections.Generic.List<double>();
    public static System.Diagnostics.Process Processo;
    public static void Iniciar(string argumentos)
    {
        var info = new System.Diagnostics.ProcessStartInfo("ffmpeg", argumentos)
            { UseShellExecute = false, RedirectStandardInput = true, RedirectStandardOutput = true, CreateNoWindow = true };
        Processo = System.Diagnostics.Process.Start(info);
        Relogio.Start();
        new Thread(() =>
        {
            string l;
            while ((l = Processo.StandardOutput.ReadLine()) != null)
            {
                if (!l.StartsWith("out_time_us=")) continue;
                long us;
                if (long.TryParse(l.Substring(12), out us) && us > 0)
                    lock (Diferencas) Diferencas.Add(Relogio.Elapsed.TotalSeconds - us / 1e6);
            }
        }) { IsBackground = true }.Start();
    }
    // quanto o vídeo está atrás do relógio (mediana das amostras)
    public static double Atraso()
    {
        lock (Diferencas)
        {
            if (Diferencas.Count == 0) return 0;
            var d = new System.Collections.Generic.List<double>(Diferencas); d.Sort();
            return d[d.Count / 2];
        }
    }
    public static void Parar() { Processo.StandardInput.Write("q"); Processo.WaitForExit(30000); }
}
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
    [Bagunca]::Empilhar($g.Linhas, $g.Sx, $g.Sy)
    Anotar 'Ícones empilhados como o Windows arruma, sem seções.'
    [Mao]::Ir(3500, 1900, 300)
    Start-Sleep 1

    # --- 3. grava ---
    if (-not $SemGravar) {
        # tela inteira em 4K pela placa de vídeo (Desktop Duplication + NVENC): sem perder quadros
        [Gravador]::Iniciar('-y -loglevel error -nostats -progress pipe:1 -f lavfi -i ddagrab=output_idx=0:framerate=30:draw_mouse=1,hwdownload,format=bgra,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p -c:v h264_nvenc -preset p5 -cq 16 -colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv "' + (Join-Path $pastaVideo 'gravacao-bruta.mkv') + '"')
        $ffmpeg = [Gravador]::Processo
        Anotar 'Gravando.'
    } else { [Gravador]::Relogio.Start() }
    [Mao]::Esperar(1500)
    [Mao]::Esperar(800)
    Fala 1   # ícones empilhados
    # seleciona todos e arrasta para a direita, liberando o lado esquerdo para as seções
    Fala 2
    [Mao]::Ir((CX 24), (CY 9), 900); [Mao]::Esperar(200); [Mao]::Clicar(); [Mao]::Esperar(300)
    [Windows.Forms.SendKeys]::SendWait('^a'); [Mao]::Esperar(900)
    $primeiro = Icones | Sort-Object X, Y | Select-Object -First 1
    [Mao]::Arrastar($primeiro.X + [int]($g.Sx / 2), $primeiro.Y + (S 30), $primeiro.X + [int]($g.Sx / 2) + 14 * $g.Sx, $primeiro.Y + (S 30), 1600)
    [Mao]::Esperar(500)
    [Mao]::Ir((CX 26), (CY 14), 700); [Mao]::Esperar(150); [Mao]::Clicar(); [Mao]::Esperar(400)
    Anotar ('Ícones arrastados para a direita: mais à esquerda agora na coluna ' + [math]::Round(((Icones | Measure-Object X -Minimum).Minimum - $g.Esq) / $g.Sx))
    Fala 3   # abra o programa

    # --- 4. abre o programa pelo atalho ---
    $atalho = Achar 'Organizador de Ícones*'
    $script:destaque = @([Gravador]::Relogio.Elapsed.TotalSeconds, ($atalho.X + [int]($g.Sx / 2)), ($atalho.Y + (S 26)))
    [Mao]::Esperar(1800)
    [Mao]::Ir($atalho.X + [int]($g.Sx / 2), $atalho.Y + (S 30), 1200); [Mao]::Esperar(200)
    [Mao]::Duplo()
    $janela = $null
    $esperaIni = [Gravador]::Relogio.Elapsed.TotalSeconds
    for ($t = 0; $t -lt 225 -and -not $janela; $t++) {
        [Mao]::Esperar(400)
        $janela = Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq 'Organizador de Ícones' } | Select-Object -First 1
    }
    if (-not $janela) { throw 'A janela do programa não abriu.' }
    $esperaFim = [Gravador]::Relogio.Elapsed.TotalSeconds
    # demora para abrir: o trecho parado sai do vídeo
    if ($esperaFim - $esperaIni -gt 3) { [void]$trechos.Add(@(($esperaIni + 1.2), ($esperaFim - 0.3), 0)) }
    Anotar ('O programa levou ' + [math]::Round($esperaFim - $esperaIni, 1) + ' s para abrir.')
    [Mao]::Esperar(1200)
    $h = $janela.MainWindowHandle
    function Origem { $o = New-Object Mao+P; [void][Mao]::ClientToScreen($h, [ref]$o); $o }
    Fala 4   # arraste a janela
    $o = Origem
    [Mao]::Arrastar($o.X + (S 300), $o.Y - (S 16), 3840 - (S 560) - 120 + (S 300), 260 - (S 16), 900)
    $o = Origem
    function Cartao($i) { [Mao]::Ir($o.X + (S 280), $o.Y + (S (254 + 96 * $i)), 900); [Mao]::Esperar(200); [Mao]::Clicar() }
    Anotar 'Programa aberto.'
    Fala 5   # perfil desta tela
    [Mao]::Ir($o.X + (S 280), $o.Y + (S 150), 900)

    # --- 5. Editar seções: desenha as mesmas seções do secoes.txt de verdade ---
    Fala 6   # clique em Editar seções
    Cartao 1
    [Mao]::Esperar(2500)
    Fala 7   # a tela vira uma grade
    $n = 8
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
    Fala 15
    $larguraEd = $g.Colunas * $g.Sx; $lb = S 900
    $barraDir = $g.Esq + [int](($larguraEd - $lb) / 2) + $lb
    [Mao]::Ir($barraDir - (S 12) - (S 75), $g.Topo + (S 48), 1100); [Mao]::Esperar(250)
    [Mao]::Clicar()
    Anotar 'Seções salvas.'
    [Mao]::Esperar(1500)
    Fala 16  # painéis no papel de parede

    # --- 6. arrasta cada ícone para o lugar que ele tem na arrumação de verdade ---
    Fala 17
    $alvos = Get-Content (Join-Path $backup 'posicoes.txt') -Encoding UTF8 | ForEach-Object {
        $partes = $_ -split "`t", 3; [pscustomobject]@{ X = [int]$partes[0]; Y = [int]$partes[1]; Nome = $partes[2] } } |
        ForEach-Object {
            # seção do alvo: a de retângulo mais perto do centro do ícone (uma seção de cada vez)
            $px = $_.X + [int]($g.Sx / 2); $py = $_.Y + (S 30); $melhor = 999; $dist = [double]::MaxValue
            for ($k = 0; $k -lt $secoesReais.Count; $k++) {
                $s = $secoesReais[$k]
                $x1 = (CX $s.Col) - $g.Sx / 2; $x2 = (CX ($s.Col + $s.Larg - 1)) + $g.Sx / 2
                $y1 = (CY $s.Lin) - $g.Sy / 2; $y2 = (CY ($s.Lin + $s.Alt)) + $g.Sy / 2
                $dx = [math]::Max(0.0, [math]::Max($x1 - $px, $px - $x2)); $dy = [math]::Max(0.0, [math]::Max($y1 - $py, $py - $y2))
                if ($dx + $dy -lt $dist) { $dist = $dx + $dy; $melhor = $k }
            }
            $_ | Add-Member -NotePropertyName Secao -NotePropertyValue $melhor -PassThru } |
        Sort-Object Secao, { [math]::Round($_.Y / $g.Sy) }, X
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
    $arrIni = $script:falaFim; $arrFim = [Gravador]::Relogio.Elapsed.TotalSeconds
    if ($arrFim - $arrIni -gt 8) {
        $fator = [math]::Round(($arrFim - $arrIni) / 7, 2)
        [void]$trechos.Add(@($arrIni, $arrFim, $fator))
        Anotar "Arrasto acelerado $($fator)x no vídeo ($([math]::Round($arrFim - $arrIni)) s viram 7 s)."
    }
    [Mao]::Esperar(400)

    # --- 7. Gravar posição dos ícones ---
    Fala 18
    Cartao 2
    [Mao]::Esperar(2500)
    Fala 19

    # --- 7b. marca a seção que recebe os ícones novos (no editor, depois de gravar) ---
    Fala 20
    Fala 21
    Cartao 1
    [Mao]::Esperar(2500)
    Fala 22
    $rec = $secoesReais | Where-Object { $_.Regras -contains '*' } | Select-Object -First 1
    if (-not $rec) { $rec = $secoesReais[$secoesReais.Count - 1] }
    [Mao]::Ir((CX ($rec.Col + [int]($rec.Larg / 2))), (CY ($rec.Lin + 1)), 900); [Mao]::Esperar(300)
    [Mao]::Direito(); [Mao]::Esperar(700)
    foreach ($k in '{DOWN}', '{DOWN}') { [Windows.Forms.SendKeys]::SendWait($k); [Mao]::Esperar(300) }
    [Mao]::Esperar(400)
    [Windows.Forms.SendKeys]::SendWait('{ENTER}')
    [Mao]::Esperar(600)
    Fala 23
    [Mao]::Ir($barraDir - (S 12) - (S 75), $g.Topo + (S 48), 1100); [Mao]::Esperar(250)
    [Mao]::Clicar()
    [Mao]::Esperar(2000)

    # --- 8. bagunça alguns e manda arrumar ---
    Fala 24
    $zona = @(@(14, 3), @(18, 6), @(15, 10), @(21, 4), @(24, 12), @(19, 14), @(26, 8))
    $escolhidos = $movidos | Sort-Object { $rnd2.Next() } | Select-Object -First $zona.Count
    $i = 0
    foreach ($a in $escolhidos) {
        $ic = Icones | Where-Object { $_.Nome -eq $a.Nome } | Select-Object -First 1
        [Mao]::Arrastar($ic.X + [int]($g.Sx / 2), $ic.Y + (S 30), (CX $zona[$i][0]), (CY $zona[$i][1]), 500)
        $i++
    }
    [Mao]::Esperar(300)
    Fala 25
    Cartao 0
    [Mao]::Esperar(2500)
    Fala 26
    [Mao]::Ir($o.X + (S 470), $o.Y + (S (254 + 96 * 3)), 900)
    Fala 27
    [Mao]::Ir($o.X + (S 470), $o.Y + (S (254 + 96 * 4)), 700)
    Fala 0   # espera a última fala terminar
    [Mao]::Esperar(1500)
}
catch { Anotar ('ERRO: ' + $_.Exception.Message); $interrompido = $true }
finally {
    if ($ffmpeg) {
        $fimVideo = [Gravador]::Relogio.Elapsed.TotalSeconds
        $atraso = [Gravador]::Atraso()
        [Gravador]::Parar(); Anotar ('Gravação parada. Início do vídeo atrasado ' + [math]::Round($atraso, 2) + ' s em relação ao roteiro.')
        # guarda os tempos da gravação: dá para montar de novo com -SoMontar, sem regravar
        @{ Legendas = $legendas; Trechos = $trechos; Atraso = $atraso; FimVideo = $fimVideo; Destaque = $destaque } | Export-Clixml (Join-Path $pastaVideo 'tempos-da-gravacao.xml')
        if (-not $interrompido) {
            try { Montar } catch { Anotar ('ERRO ao montar o vídeo: ' + $_.Exception.Message) }
        }
    }
    # --- 9. devolve como estava ---
    try {
        Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq 'Organizador de Ícones' } | ForEach-Object { $_.CloseMainWindow() | Out-Null }
        Copy-Item (Join-Path $backup 'secoes.txt') $secoes -Force
        Anotar ([OrganizarIcones.Programa]::ArrumarAgora($raiz))
        try { (New-Object -ComObject Shell.Application).UndoMinimizeALL() } catch { }
    } catch { Anotar ('ERRO ao devolver: ' + $_.Exception.Message) }
    Anotar 'Fim: configuração e arrumação de antes devolvidas.'
}
