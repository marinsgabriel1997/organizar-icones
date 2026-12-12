# Mostra a área de trabalho, tira um print (metade do tamanho) e devolve as janelas.
param([string]$saida = "$PSScriptRoot\..\print-area-de-trabalho.png")
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace W -Name U -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
[W.U]::SetProcessDPIAware() | Out-Null
$shell = New-Object -ComObject Shell.Application
$shell.ToggleDesktop()
Start-Sleep -Milliseconds 1500
$w = 3840; $h = 2160
$bmp = New-Object Drawing.Bitmap $w, $h
$g = [Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen(0, 0, 0, 0, $bmp.Size)
$shell.ToggleDesktop()
$meio = New-Object Drawing.Bitmap $bmp, ($w / 2), ($h / 2)
$meio.Save($saida, [Drawing.Imaging.ImageFormat]::Png)
Write-Host "Print: $saida"
