$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Set-Location (Join-Path $PSScriptRoot '..')
$version = '4.0.2.0'
$msbuild = Get-Command msbuild -ErrorAction Stop
foreach ($project in @('windows-app/DroidLink.csproj', 'windows-setup/DroidLinkSetup.csproj')) {
    & $msbuild.Source $project /t:Rebuild /p:Configuration=Release /p:Platform=AnyCPU /nologo /v:minimal
    if ($LASTEXITCODE -ne 0) { throw "MSBuild failed: $project" }
}
$exe = 'windows-app/bin/Release/DroidLink.exe'
$setup = 'windows-setup/bin/Release/DroidLink-Setup.exe'
foreach ($file in @($exe, $setup)) {
    if (!(Test-Path $file)) { throw "Missing build output: $file" }
    if ((Get-Item $file).VersionInfo.FileVersion -ne $version) { throw "Wrong file version: $file" }
}
$out = Join-Path (Get-Location) 'build/windows'
$payload = Join-Path $out 'DroidLink-payload'
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory -Path (Join-Path $payload 'dist') -Force | Out-Null
Copy-Item $exe (Join-Path $payload 'dist/DroidLink.exe')
Copy-Item -Path 'server','assets','LICENSE' -Destination $payload -Recurse
Copy-Item $setup (Join-Path $out 'DroidLink-Setup.exe')
Compress-Archive -Path $payload -DestinationPath (Join-Path $out 'DroidLink-PC.zip')
# Verify the archive uses the layout expected by the installer and includes no local config.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $out 'DroidLink-PC.zip'))
try {
    $names = @($zip.Entries | ForEach-Object { $_.FullName.Replace('\','/') })
    foreach ($name in @('DroidLink-payload/dist/DroidLink.exe','DroidLink-payload/server/package.json','DroidLink-payload/LICENSE')) {
        if ($names -notcontains $name) { throw "Missing payload entry: $name" }
    }
    if ($names -match '(^|/)(settings.ini|node_modules|keystore.properties|local.properties)(/|$)') { throw 'Local files must not be bundled.' }
} finally { $zip.Dispose() }
Remove-Item $payload -Recurse -Force
Get-ChildItem $out -File | Get-FileHash -Algorithm SHA256 | ForEach-Object {
    "{0}  {1}" -f $_.Hash.ToLowerInvariant(), (Split-Path $_.Path -Leaf)
} | Set-Content (Join-Path $out 'SHA256SUMS.txt') -Encoding ascii
Write-Host "Validated Windows build and installer bundle: $out"
