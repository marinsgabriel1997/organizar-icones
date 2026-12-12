# Compila o trecho em C# do organizar-icones.ps1 sem executar nada, para achar erros de código.
$script = Join-Path $PSScriptRoot '..\organizar-icones.ps1'
$texto = [IO.File]::ReadAllText((Resolve-Path $script), [Text.Encoding]::UTF8)
$ini = $texto.IndexOf("`$codigo = @'") ; $ini = $texto.IndexOf("`n", $ini) + 1
$fim = $texto.IndexOf("`n'@", $ini)
$codigo = $texto.Substring($ini, $fim - $ini)
try {
    Add-Type -TypeDefinition $codigo -ReferencedAssemblies System.Drawing, System.Windows.Forms -ErrorAction Stop
    Write-Host 'Compilou sem erros.'
} catch {
    Write-Host $_.Exception.Message
    exit 1
}
