# Larp by Ox • V11.2 • GPL-3.0-or-later
[CmdletBinding()]
param([string]$Sortie, [switch]$SourcesSeulement, [string]$DXC='dxc.exe')
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
function Invoke-OxGit([string[]]$ParamsGit) {
    & git -C $root @ParamsGit
    if ($LASTEXITCODE -ne 0) { throw 'Échec de la lecture du dépôt Git.' }
}
$pending=Invoke-OxGit -ParamsGit @('status','--porcelain','--','Ox','Moteur','Ombres')
if ($pending) { throw 'Enregistre les changements de Ox, Moteur et Ombres dans un commit avant de construire.' }
if (!$Sortie) { $Sortie=Join-Path ([IO.Path]::GetTempPath()) ('Ox-'+[Guid]::NewGuid().ToString('N').Substring(0,8)) }
$Sortie=[IO.Path]::GetFullPath($Sortie)
if ((Test-Path -LiteralPath $Sortie) -or $Sortie.StartsWith(($root+[IO.Path]::DirectorySeparatorChar),[StringComparison]::OrdinalIgnoreCase)) { throw 'Choisis un nouveau dossier hors du dépôt.' }
$work=Join-Path $Sortie 'Entree'
[void][IO.Directory]::CreateDirectory($work)
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$oxArchive=Join-Path $Sortie 'Ox.zip'
Invoke-OxGit -ParamsGit @('archive','--format=zip','-o',$oxArchive,'HEAD','--','Ox')
[IO.Compression.ZipFile]::ExtractToDirectory($oxArchive,$work)
$src=Join-Path $work 'Ox/Sources'
$archive=Join-Path $src 'Moteur-112.zip'
Invoke-OxGit -ParamsGit @('archive','--format=zip','-o',$archive,'HEAD','--','Moteur','Ombres')
$patch=Join-Path $src 'modifications.patch'
# Le correctif historique de la V11 reste disponible dans Git.
[IO.File]::Delete($patch)
if ($SourcesSeulement) {
    Write-Output $archive
    return
}
# Compiler les variantes DXIL dans le dossier de travail, hors du dépôt.
$shaders=Join-Path $Sortie 'Shaders'
$shaderArchive=Join-Path $Sortie 'Ombres.zip'
Invoke-OxGit -ParamsGit @('archive','--format=zip','-o',$shaderArchive,'HEAD','--','Ombres')
[IO.Compression.ZipFile]::ExtractToDirectory($shaderArchive,$shaders)
& (Join-Path $shaders 'Ombres/Compiler.ps1') -DXC $DXC
$variants=Join-Path $shaders 'Ombres/Sortie'
if (@(Get-ChildItem -LiteralPath $variants -Recurse -File -Filter '*.dxil').Count -ne 4) {
    throw 'La compilation des quatre variantes DXIL est incomplète.'
}
Copy-Item -LiteralPath $variants -Destination (Join-Path $work 'Ox/Programme/Ombres') -Recurse
& (Join-Path $src 'Reconstruire.ps1') -AvecMoteur -Sortie (Join-Path $Sortie 'BuildOx')
