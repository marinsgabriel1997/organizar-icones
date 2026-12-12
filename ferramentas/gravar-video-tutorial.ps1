# Grava o vídeo tutorial: ícones bagunçados -> abre o programa -> desenha as seções -> arrasta ícones
# para os painéis -> "Gravar posição dos ícones" -> bagunça alguns -> "Arrumar agora".
# O mouse anda sozinho. No fim, devolve a configuração e a arrumação que existiam antes.
# Para parar a qualquer momento: aperte Esc.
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
# Legenda do tutorial: anota o momento (desde o início da gravação) e o texto.
function Legenda($t) { [void]$legendas.Add(@($relogio.Elapsed.TotalSeconds, $t)); Anotar "Legenda: $t" }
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
    public static void Espalhar(int colunas, int linhas, int sx, int sy, int semente)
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
            pts[i] = new OrganizarIcones.PONTO { x = 17 + (celulas[i] % colunas) * sx, y = 2 + (celulas[i] / colunas) * sy };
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
        if ((GetAsyncKeyState(0x1B) & 0x8000) != 0)
        {
            mouse_event(ESQ_SOBE, 0, 0, 0, IntPtr.Zero);
            throw new Exception("PARADO: Esc apertado.");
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
$secoes = Join-Path $raiz 'secoes.txt'
Copy-Item $secoes (Join-Path $backup 'secoes.txt') -Force
$antes = Icones
$antes | ForEach-Object { "$($_.X)`t$($_.Y)`t$($_.Nome)" } | Set-Content (Join-Path $backup 'posicoes.txt') -Encoding UTF8
Anotar "Guardado: secoes.txt e posição de $($antes.Count) ícones em $backup"

$ffmpeg = $null; $interrompido = $false
try {
    # --- 2. começa do zero: sem seções, papel original, ícones espalhados ---
    Set-Content $secoes 'papel = papel-de-parede-original.jpg' -Encoding UTF8
    $P::TrocarPapel((Join-Path $raiz 'papel-de-parede-original.jpg'))
    $shell = New-Object -ComObject Shell.Application
    $shell.MinimizeAll()
    Start-Sleep 1
    [Bagunca]::Espalhar($g.Colunas - 8, $g.Linhas, $g.Sx, $g.Sy, 7)
    Anotar 'Ícones espalhados, sem seções.'
    [Mao]::Ir(3500, 1900, 300)
    Start-Sleep 1

    # --- 3. grava ---
    if (-not $SemGravar) {
        $info = New-Object Diagnostics.ProcessStartInfo 'ffmpeg'
        $info.Arguments = '-y -loglevel error -f gdigrab -framerate 30 -draw_mouse 1 -i desktop -vf scale=1920:-2 -c:v libx264 -preset ultrafast -crf 16 "' + (Join-Path $pastaVideo 'gravacao-bruta.mkv') + '"'
        $info.UseShellExecute = $false; $info.RedirectStandardInput = $true; $info.CreateNoWindow = $true
        $ffmpeg = [Diagnostics.Process]::Start($info)
        $relogio.Start()
        Anotar 'Gravando.'
    }
    [Mao]::Esperar(1000)
    Legenda 'Os ícones estão todos bagunçados. Vamos organizar em seções.'
    [Mao]::Esperar(3000)
    Legenda 'Abra o programa pelo atalho "Organizar ícones"'

    # --- 4. abre o programa pelo atalho ---
    $atalho = Achar 'Organizar ícones*'
    [Mao]::Ir($atalho.X + [int]($g.Sx / 2), $atalho.Y + (S 30), 1200); [Mao]::Esperar(300)
    [Mao]::Duplo()
    $janela = $null
    for ($t = 0; $t -lt 60 -and -not $janela; $t++) {
        [Mao]::Esperar(500)
        $janela = Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq 'Organizar ícones' } | Select-Object -First 1
    }
    if (-not $janela) { throw 'A janela do programa não abriu.' }
    [Mao]::Esperar(2000)
    $h = $janela.MainWindowHandle
    function Origem { $o = New-Object Mao+P; [void][Mao]::ClientToScreen($h, [ref]$o); $o }
    # arrasta a janela para a direita, para liberar a área de trabalho
    Legenda 'Arraste a janela para o lado, para liberar a tela'
    $o = Origem
    [Mao]::Arrastar($o.X + (S 300), $o.Y - (S 16), 3840 - (S 560) - 120 + (S 300), 260 - (S 16), 900)
    [Mao]::Esperar(1000)
    $o = Origem
    function Cartao($i) { [Mao]::Ir($o.X + (S 280), $o.Y + (S (150 + 96 * $i)), 900); [Mao]::Esperar(250); [Mao]::Clicar() }
    Anotar 'Programa aberto.'

    # --- 5. Editar seções ---
    Legenda 'Clique em "Editar seções"'
    Cartao 1
    [Mao]::Esperar(3000)
    Legenda 'A tela vira uma grade. Clique e arraste para desenhar cada seção'
    [Mao]::Esperar(2000)
    $secoesDoVideo = @(
        @{ Nome = 'Internet';    C1 = 0;  L1 = 1; C2 = 4;  L2 = 4 },
        @{ Nome = 'Ferramentas'; C1 = 0;  L1 = 5; C2 = 4;  L2 = 9 },
        @{ Nome = 'Jogos';       C1 = 5;  L1 = 1; C2 = 10; L2 = 9 },
        @{ Nome = 'Outros';      C1 = 11; L1 = 1; C2 = 21; L2 = 9 }
    )
    foreach ($s in $secoesDoVideo) {
        if ($s.Nome -ne 'Internet') { Legenda ('Desenhe a seção ' + $s.Nome) }
        [Mao]::Arrastar((CX $s.C1), (CY $s.L1), (CX $s.C2), (CY $s.L2), 1400)
        [Mao]::Esperar(400)
        Legenda ('Dê um nome para a seção: ' + $s.Nome)
        [Mao]::Esperar(200)
        foreach ($ch in $s.Nome.ToCharArray()) { [Windows.Forms.SendKeys]::SendWait([string]$ch); [Mao]::Esperar(55) }
        [Mao]::Esperar(250)
        [Windows.Forms.SendKeys]::SendWait('{ENTER}')
        [Mao]::Esperar(350)
        Anotar "Seção desenhada: $($s.Nome)"
    }
    # Outros recebe os ícones novos (botão direito -> segunda opção)
    Legenda 'Botão direito em "Outros" > "Recebe os ícones novos": o que não tiver lugar vai para lá'
    [Mao]::Ir((CX 16), (CY 5), 900); [Mao]::Esperar(400)
    [Mao]::Direito(); [Mao]::Esperar(600)
    foreach ($k in '{DOWN}', '{DOWN}') { [Windows.Forms.SendKeys]::SendWait($k); [Mao]::Esperar(220) }
    [Mao]::Esperar(500)
    [Windows.Forms.SendKeys]::SendWait('{ENTER}')
    [Mao]::Esperar(500)
    # Salvar seções
    Legenda 'Clique em "Salvar seções"'
    $larguraEd = $g.Colunas * $g.Sx; $lb = S 900
    $barraDir = $g.Esq + [int](($larguraEd - $lb) / 2) + $lb
    [Mao]::Ir($barraDir - (S 12) - (S 75), $g.Topo + (S 48), 1100); [Mao]::Esperar(500)
    [Mao]::Clicar()
    Anotar 'Seções salvas.'
    [Mao]::Esperar(2000)
    Legenda 'Os painéis aparecem no papel de parede, e todos os ícones vão para "Outros"'
    [Mao]::Esperar(4000)
    Legenda 'Agora arraste cada ícone para a seção que você quiser'

    # --- 6. arrasta alguns ícones para cada seção ---
    $destinos = @(
        @{ C = 0; L = 2; Larg = 5; Nomes = 'Google Chrome*', 'Brave*', 'Firefox*', 'Microsoft Edge*', 'Thunderbird*' },
        @{ C = 0; L = 6; Larg = 5; Nomes = 'Visual Studio Code*', 'VLC*', 'XnView*', 'Flameshot*', 'FileBot*' },
        @{ C = 5; L = 2; Larg = 6; Nomes = 'Steam*', 'Epic Games*', 'Forza Horizon*', 'Assetto Corsa*', 'Terraria*', 'Hogwarts*' }
    )
    $movidos = @()
    foreach ($d in $destinos) {
        $n = 0
        foreach ($padrao in $d.Nomes) {
            $ic = Achar $padrao
            if (-not $ic) { Anotar "Não achei $padrao"; continue }
            $c = $d.C + ($n % $d.Larg); $l = $d.L + [math]::Floor($n / $d.Larg)
            [Mao]::Arrastar($ic.X + [int]($g.Sx / 2), $ic.Y + (S 30), (CX $c), (CY $l) - (S 10), 800)
            $movidos += $ic.Nome; $n++
        }
    }
    Anotar "Arrastados: $($movidos.Count) ícones."
    [Mao]::Esperar(1000)

    # --- 7. Gravar posição dos ícones ---
    Legenda 'Clique em "Gravar posição dos ícones": cada ícone ganha o seu lugar'
    Cartao 2
    [Mao]::Esperar(5000)

    # --- 8. bagunça alguns e manda arrumar ---
    Legenda 'Se os ícones se bagunçarem...'
    $zona = @(@(24, 3), @(27, 5), @(25, 8), @(28, 11), @(24, 13), @(26, 1))
    $i = 0
    foreach ($nome in ($movidos | Select-Object -First 6)) {
        $ic = Icones | Where-Object { $_.Nome -eq $nome } | Select-Object -First 1
        [Mao]::Arrastar($ic.X + [int]($g.Sx / 2), $ic.Y + (S 30), (CX $zona[$i][0]), (CY $zona[$i][1]), 700)
        $i++
    }
    [Mao]::Esperar(1000)
    Legenda '...clique em "Arrumar agora": cada um volta para a sua seção'
    Cartao 0
    [Mao]::Esperar(4000)
    Legenda 'Ligue "Arrumar ao iniciar o Windows" e "Arrumar ícones novos sozinho" para ficar sempre assim'
    [Mao]::Ir($o.X + (S 470), $o.Y + (S (150 + 96 * 3)), 900); [Mao]::Esperar(1200)
    [Mao]::Ir($o.X + (S 470), $o.Y + (S (150 + 96 * 4)), 700)
    [Mao]::Esperar(4000)
}
catch { Anotar ('ERRO: ' + $_.Exception.Message); $interrompido = $true }
finally {
    if ($ffmpeg) {
        $fimVideo = $relogio.Elapsed.TotalSeconds
        $ffmpeg.StandardInput.Write('q'); $ffmpeg.WaitForExit(30000) | Out-Null; Anotar 'Gravação parada.'
      if (-not $interrompido) {
        # legendas no formato ASS, queimadas no vídeo final
        function Tempo($s) { $ts = [TimeSpan]::FromSeconds($s); '{0}:{1:00}:{2:00}.{3:00}' -f $ts.Hours, $ts.Minutes, $ts.Seconds, [int]($ts.Milliseconds / 10) }
        $ass = @('[Script Info]', 'ScriptType: v4.00+', 'PlayResX: 1920', 'PlayResY: 1080', '',
            '[V4+ Styles]',
            'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding',
            'Style: Legenda,Segoe UI Semibold,40,&H00FFFFFF,&H00FFFFFF,&H40261D17,&H40261D17,0,0,0,0,100,100,0,0,3,18,0,2,120,120,110,1', '',
            '[Events]', 'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text')
        for ($k = 0; $k -lt $legendas.Count; $k++) {
            $ini2 = $legendas[$k][0]; $fim2 = if ($k + 1 -lt $legendas.Count) { $legendas[$k + 1][0] } else { $fimVideo }
            $ass += 'Dialogue: 0,' + (Tempo $ini2) + ',' + (Tempo $fim2) + ',Legenda,,0,0,0,,' + $legendas[$k][1]
        }
        [IO.File]::WriteAllText((Join-Path $pastaVideo 'legendas.ass'), ($ass -join "`r`n"), (New-Object Text.UTF8Encoding $false))
        Anotar 'Juntando as legendas ao vídeo...'
        Push-Location $pastaVideo
        & ffmpeg -y -loglevel error -i gravacao-bruta.mkv -vf "subtitles=legendas.ass" -c:v libx264 -preset slow -crf 24 -pix_fmt yuv420p -movflags +faststart tutorial-organizar-icones.mp4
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
