# Cria na area de trabalho o atalho "Arrumar area de trabalho", que aplica as secoes na hora (sem abrir janela).
$pasta = $PSScriptRoot
$nome = 'Arrumar ' + [char]0x00E1 + 'rea de trabalho.lnk'
$atalho = Join-Path ([Environment]::GetFolderPath('Desktop')) $nome
$ws = New-Object -ComObject WScript.Shell
$lnk = $ws.CreateShortcut($atalho)
$lnk.TargetPath = Join-Path $pasta 'icones-silencioso.exe'
$lnk.Arguments = 'secoes "' + (Join-Path $pasta 'secoes.txt') + '"'
$lnk.WorkingDirectory = $pasta
$lnk.IconLocation = "$env:SystemRoot\System32\shell32.dll,34"
$lnk.Description = 'Organiza os icones da area de trabalho em secoes agora'
$lnk.Save()
Write-Host "Atalho criado: $atalho"
