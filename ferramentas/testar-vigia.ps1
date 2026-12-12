# Testa o "Arrumar ícones novos sozinho": liga a vigia, cria um atalho de teste na área de trabalho,
# confere se ele foi para uma seção e apaga o atalho de teste. A vigia fica ligada no fim.
$raiz = Resolve-Path (Join-Path $PSScriptRoot '..')
$script = Join-Path $raiz 'organizar-icones.ps1'
$texto = [IO.File]::ReadAllText($script, [Text.Encoding]::UTF8)
$ini = $texto.IndexOf("`$codigo = @'") ; $ini = $texto.IndexOf("`n", $ini) + 1
$fim = $texto.IndexOf("`n'@", $ini)
Add-Type -TypeDefinition $texto.Substring($ini, $fim - $ini) -ReferencedAssemblies System.Drawing, System.Windows.Forms
[OrganizarIcones.Programa]::Script = $script
[OrganizarIcones.Programa]::Pasta = "$raiz"
[OrganizarIcones.Programa]::AtivarDpi()

Write-Host ([OrganizarIcones.Programa]::LigarVigia($true))
Start-Sleep 10   # a vigia espera a área de trabalho carregar antes de começar a olhar

$teste = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Teste arrumar na hora.lnk'
$ws = New-Object -ComObject WScript.Shell
$lnk = $ws.CreateShortcut($teste); $lnk.TargetPath = "$env:SystemRoot\notepad.exe"; $lnk.Save()
Write-Host 'Atalho de teste criado. Esperando 3 segundos...'
Start-Sleep 1
$antes = [OrganizarIcones.Programa]::IconesNaTela() | Where-Object Nome -like 'Teste arrumar*'
Write-Host ("Logo que apareceu: x={0} y={1}" -f $antes.X, $antes.Y)
Start-Sleep 5
$depois = [OrganizarIcones.Programa]::IconesNaTela() | Where-Object Nome -like 'Teste arrumar*'
Write-Host ("Depois da vigia:   x={0} y={1}" -f $depois.X, $depois.Y)
Get-Content (Join-Path $raiz 'organizar-icones.log') -Tail 3 -Encoding UTF8

Remove-Item $teste
Write-Host 'Atalho de teste apagado.'
