# Abre o editor de seções por 3 segundos, tira um print da tela e fecha sem gravar nada (para conferir o visual).
param([string]$saida = "$PSScriptRoot\..\docs\editor-de-secoes.png")
$script = Join-Path $PSScriptRoot '..\organizar-icones.ps1'
$pasta = Split-Path (Resolve-Path $script)
$texto = [IO.File]::ReadAllText((Resolve-Path $script), [Text.Encoding]::UTF8)
$ini = $texto.IndexOf("`$codigo = @'"); $ini = $texto.IndexOf("`n", $ini) + 1
$fim = $texto.IndexOf("`n'@", $ini)
Add-Type -TypeDefinition $texto.Substring($ini, $fim - $ini) -ReferencedAssemblies System.Drawing, System.Windows.Forms
[OrganizarIcones.Programa]::AtivarDpi()
[System.Windows.Forms.Application]::EnableVisualStyles()
[OrganizarIcones.Tema]::Escala = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero).DpiX / 96
$papel = $null
$secoes = [OrganizarIcones.Secoes]::LerConfig((Join-Path $pasta 'secoes.txt'), [ref]$papel)
$grade = [OrganizarIcones.Secoes]::MedirGrade()
$editor = New-Object OrganizarIcones.EditorDeSecoes $grade, $secoes
$relogio = New-Object System.Windows.Forms.Timer
$relogio.Interval = 3000
$relogio.Add_Tick({
    $relogio.Stop()
    $b = $editor.Bounds
    $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
    $meio = New-Object Drawing.Bitmap $bmp, ($b.Width / 2), ($b.Height / 2)
    $meio.Save($saida, [Drawing.Imaging.ImageFormat]::Png)
    $editor.Close()
})
$relogio.Start()
$shell = New-Object -ComObject Shell.Application
$shell.MinimizeAll(); Start-Sleep -Milliseconds 600
[void]$editor.ShowDialog()
$shell.UndoMinimizeALL()
Write-Host "Print: $saida"
