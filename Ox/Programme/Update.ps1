# Larp by Ox • GPL-3.0-or-later
# Invoked by the launcher in a fresh Windows PowerShell process, with the
# installation root (never Programme) as its working directory.
[CmdletBinding()]
param([ValidateSet('Check','Install')][string]$Mode='Check',
      [int]$LauncherPid=0, [string]$ExpectedTag='', [string]$ExpectedHash='')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$root=Split-Path -Parent $PSScriptRoot
$launcher=Join-Path $root 'Larp by Ox.exe'
$oxOut=[IO.StreamWriter]::new([Console]::OpenStandardOutput(),[Text.UTF8Encoding]::new($false))
$oxOut.AutoFlush=$true
function Send-Ox([string]$Text,[int]$Percent=-1,[string]$Kind='INFO') {
    $msg=$Text -replace '[\r\n\t|]',' '
    $oxOut.WriteLine("OX|$Kind|$Percent|$msg")
}
. (Join-Path $PSScriptRoot 'Installation.ps1')
function Get-OxLatest {
    $url='https://api.github.com/repos/oxmaka/Larp-by-Ox/releases/latest'
    Add-Type -AssemblyName System.Net.Http
    $handler=[Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect=$false
    $http=[Net.Http.HttpClient]::new($handler)
    $response=$null
    try {
        $http.Timeout=[TimeSpan]::FromSeconds(20)
        $http.MaxResponseContentBufferSize=2MB
        $http.DefaultRequestHeaders.UserAgent.ParseAdd('Larp-by-Ox/11.3.0')
        $http.DefaultRequestHeaders.Accept.ParseAdd('application/vnd.github+json')
        $response=$http.GetAsync($url).GetAwaiter().GetResult()
        if ([int]$response.StatusCode -in 403,429) { throw 'Limite de requêtes GitHub atteinte. Réessaie plus tard.' }
        if (!$response.IsSuccessStatusCode) { throw "GitHub indisponible (HTTP $([int]$response.StatusCode)). Réessaie plus tard." }
        $bytes=$response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
        return ([Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json)
    } catch {
        if ($_.Exception.Message -match '^(Limite de requêtes GitHub|GitHub indisponible)') { throw }
        throw 'Vérification impossible. Vérifie ta connexion à GitHub et réessaie.'
    } finally { if ($response) { $response.Dispose() }; $http.Dispose() }
}
function Resolve-OxUpdate($Release,[Version]$Installed) {
    $tag=[string]$Release.tag_name
    if (($Release.draft -isnot [bool]) -or ($Release.prerelease -isnot [bool]) -or $Release.draft -or $Release.prerelease -or
        $tag -cnotmatch '^v(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})(?:\.(0|[1-9][0-9]{0,3}))?$') {
        throw 'Aucune version stable compatible identifiée.'
    }
    $repo='https://github.com/oxmaka/Larp-by-Ox/releases'
    if ($Release.html_url -cne "$repo/tag/$tag") { throw 'Dépôt GitHub inattendu.' }
    $version=[Version]::new([int]$Matches[1],[int]$Matches[2],[int]$Matches[3],0)
    if ($version -le $Installed) { return [pscustomobject]@{Tag=$tag;Version=$version;Available=$false} }
    $short=$version.ToString(2)
    $long=$version.ToString(3)
    $okNames=@("Larp-by-Ox-V$long-Win64.zip")
    if ($version.Build -eq 0) { $okNames+="Larp-by-Ox-V$short-Win64.zip" }
    $chosen=@($Release.assets | Where-Object { $_.name -cin $okNames -and $_.state -ceq 'uploaded' })
    if ($chosen.Count -ne 1) { throw 'La version publiée ne contient pas un unique ZIP Win64 compatible.' }
    $a=$chosen[0]
    $url="$repo/download/$tag/$($a.name)"
    if ($a.browser_download_url -cne $url -or [long]$a.size -lt 1 -or [long]$a.size -gt 512MB -or
        $a.digest -cnotmatch '^sha256:([a-fA-F0-9]{64})$') { throw 'Adresse, taille ou empreinte SHA-256 GitHub invalide. Mise à jour annulée.' }
    return [pscustomobject]@{Tag=$tag;Version=$version;Available=$true;Hash=$Matches[1];Address=$url;Size=[long]$a.size}
}
function Expand-OxPackage([string]$Archive,[string]$Dest,$Release) {
    if ([IO.FileInfo]::new($Archive).Length -ne $Release.Size -or !(Test-OxHash $Archive $Release.Hash)) {
        throw 'Le ZIP est incomplet ou ne correspond pas à son empreinte GitHub.'
    }
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $Dest) { throw 'Dossier de préparation déjà occupé.' }
    [void][IO.Directory]::CreateDirectory($Dest)
    $zip=[IO.Compression.ZipFile]::OpenRead($Archive)
    $files=@{}
    $total=0L
    try {
        if ($zip.Entries.Count -gt 4096) { throw 'Trop de fichiers dans le ZIP.' }
        foreach ($entry in $zip.Entries) {
            $name=$entry.FullName
            if ($name -ceq 'Larp by Ox/') { continue }
            if (!$name.StartsWith('Larp by Ox/',[StringComparison]::Ordinal)) { throw 'Racine du ZIP incorrecte.' }
            $rel=$name.Substring(11)
            if ($rel -cnotmatch '^(?:Larp by Ox\.exe|Lisez-moi\.txt|(?:Programme|Sources)/.+|(?:Programme|Sources)/)$') { throw 'Contenu inattendu du ZIP.' }
            foreach ($part in $rel.TrimEnd('/').Split('/')) {
                if ($part -notmatch '^[\p{L}0-9_. +()-]+$' -or $part -match '[. ]$|^(con|nul|prn|aux|com[0-9]|lpt[0-9])(?:\.|$)' -or $part.Length -gt 128) {
                    throw 'Chemin de fichier invalide dans le ZIP.'
                }
            }
            if ($rel.EndsWith('/')) { continue }
            $total+=$entry.Length
            if ($files.ContainsKey($rel) -or $total -gt 1GB -or $entry.Length -gt 512MB) { throw 'Taille excessive ou doublon dans le ZIP.' }
            $file=[IO.Path]::GetFullPath((Join-Path $Dest $rel))
            if (!$file.StartsWith(($Dest+[IO.Path]::DirectorySeparatorChar),[StringComparison]::OrdinalIgnoreCase)) { throw 'Chemin de fichier hors du ZIP.' }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$file)
            $files[$rel]=$file
        }
    } finally { $zip.Dispose() }
    foreach ($rel in 'Larp by Ox.exe','Lisez-moi.txt','Programme/Session.ps1','Programme/bin/larp.exe','Sources/SHA256SUMS.txt') {
        if (!$files.ContainsKey($rel)) { throw "Archive incomplète. Fichier manquant • $rel" }
    }
    $manifest=$files['Sources/SHA256SUMS.txt']
    $files.Remove('Sources/SHA256SUMS.txt')
    if ([IO.FileInfo]::new($manifest).Length -gt 2MB) { throw 'Manifeste trop volumineux.' }
    foreach ($line in [IO.File]::ReadAllLines($manifest)) {
        if ($line -notmatch '^([a-f0-9]{64})  (.+)$') { throw 'Manifeste SHA-256 incorrect.' }
        $rel=$Matches[2];$sum=$Matches[1]
        if (!$files.ContainsKey($rel) -or !(Test-OxHash $files[$rel] $sum)) { throw 'Le contrôle des fichiers du lanceur a échoué.' }
        $files.Remove($rel)
    }
    if ($files.Count -gt 0) { throw 'Des fichiers ne figurent pas dans le manifeste.' }
    $exe=Join-Path $Dest 'Larp by Ox.exe'
    $meta=[Reflection.AssemblyName]::GetAssemblyName($exe)
    if ($meta.Name -cne 'Larp by Ox' -or $meta.Version -ne $Release.Version) { throw 'La version du lanceur ne correspond pas à la publication.' }
}
function Move-OxItem([string]$From,[string]$To) {
    if ([IO.Directory]::Exists($From)) { [IO.Directory]::Move($From,$To) }
    else { [IO.File]::Move($From,$To) }
}
function Switch-OxVersion([string]$RootPath,[string]$Ready,[string]$Backup,[scriptblock]$Restart) {
    $items=@('Sources','Lisez-moi.txt','Programme','Larp by Ox.exe')
    $saved=@();$added=@()
    if (Test-Path -LiteralPath $Backup) { throw 'Le dossier de sauvegarde existe déjà.' }
    [void][IO.Directory]::CreateDirectory($Backup)
    try {
        foreach ($item in $items) {
            $here=Join-Path $RootPath $item
            if (Test-Path -LiteralPath $here) {
                if (([IO.File]::GetAttributes($here) -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Lien détecté dans le dossier du lanceur.' }
                Move-OxItem $here (Join-Path $Backup $item)
                $saved+=$item
            }
        }
        foreach ($item in $items) {
            Move-OxItem (Join-Path $Ready $item) (Join-Path $RootPath $item)
            $added+=$item
        }
        & $Restart
    } catch {
        $reason=$_.Exception.Message
        try {
            foreach ($item in $added) { Move-OxItem (Join-Path $RootPath $item) (Join-Path $Ready $item) }
            foreach ($item in $saved) { Move-OxItem (Join-Path $Backup $item) (Join-Path $RootPath $item) }
        } catch { throw "Restauration incomplète. Conserve le dossier $Backup et extrais le ZIP original dans un dossier neuf." }
        throw "Installation annulée. La version précédente est en place. $reason"
    }
}
function Invoke-OxUpdate {
    $staging=$null
    $handoff=$false
    $clientProcess=$null
    try {
        [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
        $installed=[Reflection.AssemblyName]::GetAssemblyName($launcher).Version
        $offer=Resolve-OxUpdate (Get-OxLatest) $installed
        if (!$offer.Available) {
            if ($Mode -eq 'Install') { throw 'La publication a changé. Relance la vérification.' }
            Send-Ox "Aucune mise à jour. Version locale $($installed.ToString(3))  ·  GitHub $($offer.Tag)." 100 'OK'
            return
        }
        if ($Mode -eq 'Check') {
            Send-Ox "$($offer.Tag) $($offer.Hash) $($offer.Size)" 0 'UPDATE'
            return
        }
        if ($ExpectedTag -cne $offer.Tag -or $ExpectedHash -ne $offer.Hash) { throw 'La publication a changé. Relance la vérification.' }
        $clientProcess=[Diagnostics.Process]::GetProcessById($LauncherPid)
        if ($clientProcess.MainModule.FileName -ine $launcher) { throw 'Impossible de confirmer le lanceur actif.' }
        $key=[Guid]::NewGuid().ToString('N').Substring(0,10)
        $candidate=Join-Path $root ('.ox-'+$key)
        if (Test-Path -LiteralPath $candidate) { throw 'Dossier de téléchargement occupé.' }
        [void][IO.Directory]::CreateDirectory($candidate)
        $staging=$candidate
        $file=Join-Path $staging 'release.zip'
        $ready=Join-Path $staging 'next'
        $backup=Join-Path $root ('Sauvegarde-Ox-'+$installed.ToString(3)+'-'+$key)
        Save-OxDownload $offer.Address $file "Larp by Ox $($offer.Tag)"
        Send-Ox 'Vérification du ZIP, de la version et des empreintes'
        Expand-OxPackage $file $ready $offer
        [void](Add-Type -AssemblyName System.Windows.Forms)
        # Keep the PowerShell worker alive while the current launcher exits.
        # Do not send further stdout messages once the parent has closed the pipe.
        $handoff=$true
        Send-Ox 'Installation vérifiée. Redémarrage du lanceur…' 100 'RESTART'
        if (!$clientProcess.WaitForExit(30000)) { throw 'Fermeture du lanceur trop longue. Installation annulée.' }
        $gate=[Threading.Mutex]::new($false,'Local\LarpByOx-V11-UI')
        $locked=$false
        try {
            try { $locked=$gate.WaitOne(3000) } catch [Threading.AbandonedMutexException] { $locked=$true }
            if (!$locked) { throw 'Un autre lanceur est ouvert. Mise à jour annulée.' }
            Switch-OxVersion $root $ready $backup {
                $gate.ReleaseMutex()
                $script:released=$true
                Start-Process -FilePath $launcher -WorkingDirectory $root -ErrorAction Stop
            }
        } finally {
            if ($locked -and !$script:released) { $gate.ReleaseMutex() }
            $gate.Dispose()
        }
    } catch {
        if ($handoff) {
            [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Larp by Ox • Mise à jour')
        } else { Send-Ox $_.Exception.Message 0 'ERR' }
        exit 1
    } finally {
        if ($clientProcess) { $clientProcess.Dispose() }
        if ($staging -and [IO.Directory]::Exists($staging)) {
            try { [IO.Directory]::Delete($staging,$true) } catch {}
        }
    }
}
if ($MyInvocation.InvocationName -ne '.') { Invoke-OxUpdate }
