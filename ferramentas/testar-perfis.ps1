# Testa os perfis: arruma com o perfil da tela e confere que um perfil maior que a tela não mexe em nada.
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$texto = [IO.File]::ReadAllText((Join-Path $raiz 'organizar-icones.ps1'), [Text.Encoding]::UTF8)
$ini = $texto.IndexOf("`$codigo = @'") ; $ini = $texto.IndexOf("`n", $ini) + 1
$fim = $texto.IndexOf("`n'@", $ini)
Add-Type -TypeDefinition $texto.Substring($ini, $fim - $ini) -ReferencedAssemblies System.Drawing, System.Windows.Forms
$P = [OrganizarIcones.Programa]
$P::Pasta = $raiz
$P::AtivarDpi()

Write-Host ('Tela de agora: ' + [OrganizarIcones.Perfis]::Tela())
Write-Host ('Perfil desta tela: ' + [OrganizarIcones.Perfis]::PerfilDaTela($raiz))
Write-Host ('Arrumar agora: ' + $P::ArrumarAgora($raiz))

# perfil grande demais (seção começando na coluna 45), aplicado direto
$grande = Join-Path $env:TEMP 'perfil-teste-grande.txt'
Set-Content $grande "[Teste]`r`nlargura = 5`r`naltura = 2`r`ncoluna = 45`r`nlinha = 1`r`nregra = *" -Encoding UTF8
$antes = ($P::IconesNaTela() | ForEach-Object { "$($_.X),$($_.Y)" }) -join ';'
$r = [OrganizarIcones.Secoes]::Aplicar($grande, $false, $false)
$depois = ($P::IconesNaTela() | ForEach-Object { "$($_.X),$($_.Y)" }) -join ';'
Write-Host ('Perfil grande: retorno ' + $r + ', motivo: ' + [OrganizarIcones.Secoes]::UltimoNaoCabe)
Write-Host ('Ícones ficaram parados: ' + ($antes -eq $depois))
Remove-Item $grande
