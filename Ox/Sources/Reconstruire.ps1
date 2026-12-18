# Larp by Ox V11 • GPL-3.0-or-later
# Optional developer build. Produces a separate folder. Never edits the distribution.
[CmdletBinding()]
param([string]$Sortie, [switch]$AvecMoteur)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$cs=Join-Path $PSScriptRoot 'Lanceur'
$csc=Join-Path $env:SystemRoot 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
if (![IO.File]::Exists($csc)) { throw 'Compilateur C# du .NET Framework absent.' }
if (!$Sortie) { $Sortie=Join-Path $env:TEMP ('Ox-V11-'+[Guid]::NewGuid().ToString('N').Substring(0,8)) }
$Sortie=[IO.Path]::GetFullPath($Sortie)
if (Test-Path -LiteralPath $Sortie) { throw 'Indique un nouveau dossier de sortie.' }
if ($Sortie.StartsWith(($root+'\'),[StringComparison]::OrdinalIgnoreCase)) { throw 'Choisis un dossier hors de cette distribution.' }
$release=Join-Path $Sortie 'Larp by Ox'
[void][IO.Directory]::CreateDirectory($release)
foreach($item in 'Programme','Lisez-moi.txt','Sources') {
    Copy-Item -LiteralPath (Join-Path $root $item) -Destination $release -Recurse
}
$prog=Join-Path $release 'Programme'
$cs=Join-Path $release 'Sources/Lanceur'
if ($AvecMoteur) {
    $target='x86_64-pc-windows-msvc'
    $src=Join-Path $Sortie 'Travail'
    Expand-Archive -LiteralPath (Join-Path $PSScriptRoot 'Moteur-V11.zip') -DestinationPath $src
    $src=Join-Path $src 'Moteur'
    $env:CARGO_TARGET_DIR=Join-Path $Sortie 'Build'
    $env:CARGO_BUILD_JOBS='4'
    $env:RUSTFLAGS='-C target-cpu=x86-64-v3'
    $env:LARP_SHADERS_DIR=Join-Path $src 'shaders/replace'
    $env:LARP_DEFLATE_SRC=Join-Path $src 'third-party/libdeflate-1.27'
    Push-Location -LiteralPath $src
    try {
        & cargo.exe build --locked --release --target $target -p larp --bin larp
        if ($LASTEXITCODE -ne 0) { throw 'Échec de compilation du moteur.' }
    } finally { Pop-Location }
    Copy-Item -LiteralPath (Join-Path $env:CARGO_TARGET_DIR "$target/release/larp.exe") -Destination (Join-Path $prog 'bin/larp.exe') -Force
}
$exeHash=(Get-FileHash -LiteralPath (Join-Path $prog 'bin/larp.exe') -Algorithm SHA256).Hash
$session=Join-Path $prog 'Session.ps1'
$s=[IO.File]::ReadAllText($session)
$s=$s -replace "(?<=\x24engineHash=')[0-9A-Fa-f]{64}(?=')",$exeHash
if (!$s.Contains($exeHash)) { throw 'Empreinte du moteur introuvable.' }
[IO.File]::WriteAllText($session,$s,[Text.Encoding]::UTF8)
$table=@(
    '// Larp by Ox V11',
    'namespace Ox { internal static class Integrity {',
    'public static readonly System.Collections.Generic.Dictionary<string,string> Files = new System.Collections.Generic.Dictionary<string,string> {'
)
foreach ($f in Get-ChildItem -LiteralPath $prog -File -Recurse | Sort-Object FullName) {
    $rel=$f.FullName.Substring($prog.Length+1)
    if ($rel -notmatch '^[a-zA-Z0-9._\\-]+$') { throw 'Nom de fichier inattendu dans Programme.' }
    $hash=(Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    $table+='    {@"'+$rel+'","'+$hash+'"},'
}
$table+='}; } }'
[IO.File]::WriteAllLines((Join-Path $cs 'Integrity.cs'),[string[]]$table,[Text.Encoding]::UTF8)
Push-Location -LiteralPath $cs
try {
    & $csc /nologo /codepage:65001 /optimize+ /platform:x64 /target:winexe /win32manifest:app.manifest /win32icon:Ox.ico /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll '/out:..\..\Larp by Ox.exe' Ox.cs Integrity.cs Skin.cs
    if ($LASTEXITCODE -ne 0) { throw 'Échec de compilation du lanceur.' }
} finally { Pop-Location }
$sums=Join-Path $release 'Sources/SHA256SUMS.txt'
$list=foreach($f in Get-ChildItem -LiteralPath $release -Recurse -File | Sort-Object FullName) {
    if ($f.FullName -ne $sums) {
        (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()+'  '+$f.FullName.Substring($release.Length+1).Replace('\','/')
    }
}
[IO.File]::WriteAllLines($sums,[string[]]$list,[Text.Encoding]::ASCII)
Write-Host "Compilation terminée dans $release"
