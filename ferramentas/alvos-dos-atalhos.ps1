# Lista para onde aponta cada atalho .lnk da área de trabalho (do usuário e pública).
$ws = New-Object -ComObject WScript.Shell
$pastas = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('CommonDesktopDirectory'))
foreach ($p in $pastas) {
    Get-ChildItem -LiteralPath $p -Filter *.lnk | ForEach-Object {
        $l = $ws.CreateShortcut($_.FullName)
        "{0}`t{1} {2}" -f $_.Name, $l.TargetPath, $l.Arguments
    }
}
