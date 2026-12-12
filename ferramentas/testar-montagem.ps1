# Testa a montagem do vídeo tutorial sem mexer na tela: cria um vídeo bruto falso (contador na tela)
# e tempos inventados, com ações mais curtas e mais longas que as falas, e roda -SoMontar.
$ErrorActionPreference = 'Stop'
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$video = Join-Path $raiz 'video'
$duracoes = @(Get-Content (Join-Path $video 'audio\duracoes.txt') | ForEach-Object { [double]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) })
$falas = @(Get-Content (Join-Path $PSScriptRoot 'narracao-tutorial.txt') -Encoding UTF8 | Where-Object { $_.Trim() })
$atraso = 0.8
$t = 2.8
$legendas = New-Object System.Collections.ArrayList
for ($n = 1; $n -le $falas.Count; $n++) {
    [void]$legendas.Add(@($t, $falas[$n - 1], $n))
    # ação: a fala 17 demora 43 s (arrasto dos ícones), a 5 é mais curta que o áudio, as outras um pouco mais longas
    $acao = if ($n -eq 17) { 43.0 } elseif ($n -eq 5) { $duracoes[$n - 1] - 1.5 } else { $duracoes[$n - 1] + 0.25 + ($n % 3) }
    $t += $acao
}
$fimVideo = $t + 1.5
$trechos = New-Object System.Collections.ArrayList
[void]$trechos.Add(@(50.0, 60.0, 6.0))
@{ Legendas = $legendas; Trechos = $trechos; Atraso = $atraso; FimVideo = $fimVideo; Destaque = @(14.0, 300, 900) } | Export-Clixml (Join-Path $video 'tempos-da-gravacao.xml')
$dur = [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:0.0}', $fimVideo - $atraso + 1)
& ffmpeg -y -loglevel error -f lavfi -i "testsrc2=size=3840x2160:rate=30,format=yuv420p" -t $dur -c:v h264_nvenc -preset p1 (Join-Path $video 'gravacao-bruta.mkv')
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'gravar-video-tutorial.ps1') -SoMontar
