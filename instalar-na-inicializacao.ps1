# Cria um atalho na pasta Inicializar do Windows que organiza os icones em secoes a cada login.
$pasta = $PSScriptRoot
$inicializar = [Environment]::GetFolderPath('Startup')
$atalho = Join-Path $inicializar 'Organizar icones da area de trabalho.lnk'
$ws = New-Object -ComObject WScript.Shell
$lnk = $ws.CreateShortcut($atalho)
$lnk.TargetPath = Join-Path $pasta 'icones-silencioso.exe'
$lnk.Arguments = 'secoes "' + (Join-Path $pasta 'secoes.txt') + '" --esperar'
$lnk.WorkingDirectory = $pasta
$lnk.Description = 'Organiza os icones da area de trabalho em secoes'
$lnk.Save()
Write-Host "Atalho criado: $atalho"
