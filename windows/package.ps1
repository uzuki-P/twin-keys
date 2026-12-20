$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$version = (Select-String -Path pubspec.yaml -Pattern '^version:\s+(\S+)').Matches.Groups[1].Value
if (!$version) { throw 'Missing version in pubspec.yaml' }
$dir = 'build/windows/x64/runner'
if (!(Test-Path "$dir/Release/twin_keys.exe")) { throw 'Missing Windows release' }
Copy-Item windows/installer.nsi, windows/runner/resources/twin.ico -Destination $dir
$compiler = Get-Command makensis.exe -ErrorAction SilentlyContinue
if (!$compiler) { $compiler = "${env:ProgramFiles(x86)}\NSIS\makensis.exe" }
& $compiler /V2 "/DVERSION=$version" "$dir/installer.nsi"
if ($LASTEXITCODE -ne 0) { throw 'NSIS packaging failed' }

$stamp = (Get-Date).ToString('dd-MMM_HH-mm', [cultureinfo]::InvariantCulture).ToLowerInvariant()
New-Item -ItemType Directory -Force _apk | Out-Null
Copy-Item "$dir/package.exe" "_apk/twin_keys-${version}_$stamp.exe" -PassThru |
    Select-Object -ExpandProperty FullName
