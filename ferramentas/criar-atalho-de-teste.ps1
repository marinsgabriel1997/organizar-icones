# Cria (ou com -Apagar, apaga) o atalho "Teste arrumar na hora" na área de trabalho, para testar a vigia.
param([switch]$Apagar)
$teste = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Teste arrumar na hora.lnk'
if ($Apagar) { Remove-Item $teste -ErrorAction SilentlyContinue; Write-Host 'Apagado.'; exit }
$ws = New-Object -ComObject WScript.Shell
$lnk = $ws.CreateShortcut($teste); $lnk.TargetPath = "$env:SystemRoot\notepad.exe"; $lnk.Save()
Write-Host "Criado: $teste"
