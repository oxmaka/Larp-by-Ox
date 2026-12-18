# Larp by Ox • V11 • GPL-3.0-or-later
[CmdletBinding()]
param([string]$Sortie, [switch]$SourcesSeulement)
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
function Invoke-OxGit([string[]]$ParamsGit) {
    & git -C $root @ParamsGit
    if ($LASTEXITCODE -ne 0) { throw 'Échec de la lecture du dépôt Git.' }
}
$pending=Invoke-OxGit -ParamsGit @('status','--porcelain','--','Ox','Moteur')
if ($pending) { throw 'Enregistre les changements de Ox et Moteur dans un commit avant de construire.' }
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
$archive=Join-Path $src 'Moteur-V11.zip'
Invoke-OxGit -ParamsGit @('archive','--format=zip','-o',$archive,'HEAD','--','Moteur')
$patch=Join-Path $src 'modifications.patch'
$zip=[IO.Compression.ZipFile]::Open($archive,[IO.Compression.ZipArchiveMode]::Update)
try { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$patch,'modifications.patch') }
finally { $zip.Dispose() }
[IO.File]::Delete($patch)
if ($SourcesSeulement) {
    Write-Output $archive
    return
}
& (Join-Path $src 'Reconstruire.ps1') -AvecMoteur -Sortie (Join-Path $Sortie 'BuildOx')
