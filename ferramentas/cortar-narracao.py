"""Corta a narração do tutorial em uma fala por frase.

Usa a transcrição palavra por palavra do whisper (video/audio/palavras.txt) para achar onde cada
frase de narracao-tutorial.txt começa, e corta na pausa mais próxima (video/audio/pausas.txt).
Gera video/audio/fala-NN.wav e duracoes.txt, e mostra o que o whisper ouviu em cada corte.
"""
import sys, re, difflib, subprocess, unicodedata
from pathlib import Path
sys.stdout.reconfigure(encoding="utf-8")

raiz = Path(__file__).resolve().parent.parent
audio = raiz / "video" / "audio"
frases = [l.strip() for l in (raiz / "ferramentas" / "narracao-tutorial.txt").read_text(encoding="utf-8").splitlines() if l.strip()]

def norm(p):
    p = unicodedata.normalize("NFD", p.lower())
    p = "".join(c for c in p if unicodedata.category(c) != "Mn")
    return re.sub(r"[^a-z0-9]", "", p)

# palavras do whisper: [00:00:01.370 --> 00:00:01.530]   tá
palavras = []
for l in (audio / "palavras.txt").read_text(encoding="utf-8", errors="replace").splitlines():
    m = re.match(r"\[(\d+):(\d+):([\d.]+) --> (\d+):(\d+):([\d.]+)\]\s*(.*)", l)
    if not m: continue
    w = norm(m.group(7))
    if not w: continue
    ini = int(m.group(1)) * 3600 + int(m.group(2)) * 60 + float(m.group(3))
    fim = int(m.group(4)) * 3600 + int(m.group(5)) * 60 + float(m.group(6))
    palavras.append((w, ini, fim, m.group(7).strip()))

pausas = []
for l in (audio / "pausas.txt").read_text(encoding="utf-8").splitlines():
    n = re.findall(r"[\d.]+", l)
    if len(n) == 2: pausas.append((float(n[0]), float(n[1])))

# tokens das frases, lembrando onde cada frase começa
tokens, inicio_frase = [], []
for f in frases:
    inicio_frase.append(len(tokens))
    tokens += [norm(w) for w in f.split() if norm(w)]

sm = difflib.SequenceMatcher(None, tokens, [p[0] for p in palavras], autojunk=False)
mapa = {}
for a, b, n in sm.get_matching_blocks():
    for k in range(n): mapa[a + k] = b + k

def palavra_do_token(t):
    # primeiro token da frase que o whisper reconheceu
    for k in range(t, t + 6):
        if k in mapa: return mapa[k], k - t
    return None, None

total = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
                              str(audio / "narracao-completa.wav")], capture_output=True, text=True).stdout)
cortes = []   # início de cada frase (segundos)
for i, t in enumerate(inicio_frase):
    if i == 0: cortes.append(0.0); continue
    w, pulou = palavra_do_token(t)
    if w is None: sys.exit(f"Não achei o começo da frase {i+1}: {frases[i]}")
    tempo = palavras[w][1]
    # pausa que termina perto do começo da palavra (whisper costuma marcar um pouco antes/depois)
    perto = [p for p in pausas if abs(p[1] - tempo) < 0.6 or p[0] <= tempo <= p[1]]
    cortes.append(min(perto, key=lambda p: abs(p[1] - tempo)) if perto else tempo)

for f in audio.glob("fala-*.wav"): f.unlink()
dur = []
for i in range(len(frases)):
    c = cortes[i]
    ini = c[1] if isinstance(c, tuple) else c
    prox = cortes[i + 1] if i + 1 < len(cortes) else total
    fim = prox[0] if isinstance(prox, tuple) else prox
    saida = audio / f"fala-{i+1:02d}.wav"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(audio / "narracao-completa.wav"), "-ss", f"{ini:.3f}", "-to", f"{fim:.3f}",
                    "-af", "afade=t=in:d=0.02,areverse,afade=t=in:d=0.04,areverse", str(saida)], check=True)
    dur.append(fim - ini)
    ouvido = " ".join(p[3] for p in palavras if p[1] >= ini - 0.05 and p[1] < fim - 0.05)
    print(f"{i+1:2d}  {ini:6.2f}-{fim:6.2f}  {frases[i]}\n      ouviu: {ouvido}")
(audio / "duracoes.txt").write_text("\n".join(f"{d:.3f}" for d in dur) + "\n")
