# Tira um print de uma janela pelo título (para conferir a interface).
param([string]$titulo = 'Organizador de Ícones', [string]$saida = "$PSScriptRoot\..\print-janela.png")
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace W -Name J -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
public struct RECT { public int L, T, R, B; }
'@
[W.J]::SetProcessDPIAware() | Out-Null
$h = [IntPtr]::Zero
for ($i = 0; $i -lt 40 -and $h -eq [IntPtr]::Zero; $i++) {
    Start-Sleep -Milliseconds 250
    $p = Get-Process | Where-Object { $_.MainWindowTitle -eq $titulo } | Select-Object -First 1
    if ($p) { $h = $p.MainWindowHandle }
}
if ($h -eq [IntPtr]::Zero) { Write-Host "Janela '$titulo' não encontrada."; exit 1 }
[W.J]::SetForegroundWindow($h) | Out-Null
Start-Sleep -Milliseconds 600
$r = New-Object W.J+RECT
[W.J]::GetWindowRect($h, [ref]$r) | Out-Null
$bmp = New-Object Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T)
$g = [Drawing.Graphics]::FromImage($bmp)
$hdc = $g.GetHdc()
[W.J]::PrintWindow($h, $hdc, 2) | Out-Null   # 2 = desenha a janela inteira, mesmo atrás de outras
$g.ReleaseHdc($hdc)
$bmp.Save($saida, [Drawing.Imaging.ImageFormat]::Png)
Write-Host "Print: $saida"
