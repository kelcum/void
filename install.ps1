& {
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$repoRaw = 'https://raw.githubusercontent.com/kelcum/void/main'
$dest = Join-Path $env:USERPROFILE '.void'
New-Item -ItemType Directory -Force -Path $dest | Out-Null
$folder = Get-Item -LiteralPath $dest -Force
$folder.Attributes = ($folder.Attributes -band -bnot [IO.FileAttributes]::System) -bor [IO.FileAttributes]::Hidden

foreach ($name in 'void.ps1', 'void.cmd', 'void.ico') {
    $local = @("$PSScriptRoot\windows\$name", "$PSScriptRoot\$name") | Where-Object { $PSScriptRoot -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    if ($local) { Copy-Item -LiteralPath $local -Destination $dest -Force }
    else { Invoke-WebRequest -UseBasicParsing -Uri "$repoRaw/windows/$name" -OutFile (Join-Path $dest $name) }
}

$apps = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps'
if (Test-Path -LiteralPath $apps) {
    Set-Content -LiteralPath (Join-Path $apps 'void.cmd') -Encoding ASCII -Value `
        "@echo off`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$dest\void.ps1`" %*"
}

$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
$old = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
$kept = @($old -split ';' | Where-Object { $_ -and $_ -notlike '*\AppData\Local\VOID' }) -join ';'
if ($kept -ne $old.TrimEnd(';')) { $key.SetValue('Path', $kept, [Microsoft.Win32.RegistryValueKind]::ExpandString) }
$key.Close()

$shell = New-Object -ComObject WScript.Shell
foreach ($dir in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
    $lnk = Join-Path $dir 'VOID.lnk'
    $sc = $shell.CreateShortcut($lnk)
    $sc.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $sc.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$dest\void.ps1`""
    $sc.WorkingDirectory = $dest
    $sc.IconLocation = "$dest\void.ico,0"
    $sc.Description = 'VOID - send your junk to the void'
    $sc.Save()
    $bytes = [IO.File]::ReadAllBytes($lnk); $bytes[0x15] = $bytes[0x15] -bor 0x20; [IO.File]::WriteAllBytes($lnk, $bytes)
}

Start-Process ie4uinit.exe -ArgumentList '-show' -Wait -ErrorAction SilentlyContinue

Write-Host ''
Write-Host '  VOID installed.' -ForegroundColor Cyan
Write-Host '  Launch it: Win+R -> void, type void in any terminal, or the VOID shortcut.'
Write-Host ''
}
