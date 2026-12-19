# Larp by Ox • V11 • GPL-3.0-or-later
function Get-OxHash([string]$FileName) {
    $stream = [IO.File]::OpenRead($FileName)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','') }
    finally { $stream.Dispose(); $sha.Dispose() }
}
function Test-OxHash([string]$FileName, [string]$Expected) {
    return ([IO.File]::Exists($FileName) -and $Expected -match '^[0-9A-Fa-f]{64}$' -and (Get-OxHash $FileName) -eq $Expected)
}
function Assert-OxSigner([string]$FileName, [string]$Company) {
    $sig = Get-AuthenticodeSignature -LiteralPath $FileName
    if ($sig.Status -ne 'Valid' -or !$sig.SignerCertificate -or
        $sig.SignerCertificate.GetNameInfo([Security.Cryptography.X509Certificates.X509NameType]::SimpleName,$false) -ne $Company) {
        throw "Windows ne valide pas la signature de $Company pour $([IO.Path]::GetFileName($FileName)). Vérifie les certificats et la date du PC."
    }
}
function Move-OxFile([string]$From, [string]$To) {
    if ([IO.File]::Exists($To)) {
        $old = $To + '.' + [Guid]::NewGuid().ToString('N') + '.old'
        [IO.File]::Replace($From,$To,$old)
        [IO.File]::Delete($old)
    }
    else { [IO.File]::Move($From,$To) }
}
function Copy-OxFile([string]$From, [string]$To, [string]$Hash) {
    if (!$Hash) { $Hash=Get-OxHash $From }
    if (Test-OxHash $To $Hash) { return }
    $temp = $To + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::Copy($From,$temp)
        if (!(Test-OxHash $temp $Hash)) { throw "Copie incomplète de $([IO.Path]::GetFileName($From))." }
        Move-OxFile $temp $To
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
function Save-OxDownload([string]$Address,[string]$To,[string]$Label) {
    if ($Address -cnotmatch '^https://github\.com/oxmaka/Larp-by-Ox/releases/download/v[0-9]+\.[0-9]+(?:\.[0-9]+)?/Larp-by-Ox-V[0-9]+\.[0-9]+(?:\.[0-9]+)?-Win64\.zip$' -and
        $Address -cnotmatch '^https://(raw\.githubusercontent\.com/NVIDIA/DLSS/|github\.com/(NVIDIA-RTX/Streamline|libsdl-org/SDL|dashdogy/MFG-Unlocker|joeplenty/menyoo-dx12)/releases/download/|api\.nuget\.org/v3-flatcontainer/microsoft\.direct3d\.d3d12/|aka\.ms/vc14/vc_redist\.x64\.exe$)') {
        throw 'Adresse du composant inattendue.'
    }
    Add-Type -AssemblyName System.Net.Http
    for ($attempt=1; $attempt -le 3; $attempt++) {
        $client = [Net.Http.HttpClient]::new()
        $response = $source = $output = $null
        try {
            Send-Ox "Téléchargement de $Label" 0
            $client.Timeout = [TimeSpan]::FromSeconds(90)
            $client.DefaultRequestHeaders.UserAgent.ParseAdd('Larp-by-Ox/11.3.0')
            $response = $client.GetAsync($Address,[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
            $null = $response.EnsureSuccessStatusCode()
            if ($response.RequestMessage.RequestUri.Scheme -ne 'https') { throw 'Redirection HTTPS incorrecte.' }
            $length = [long]$response.Content.Headers.ContentLength
            if ($length -gt 512MB) { throw 'Taille de téléchargement inattendue.' }
            $source = $response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
            $output = [IO.File]::Create($To)
            $buf = [byte[]]::new(131072)
            $total = 0L
            $clock = [Diagnostics.Stopwatch]::StartNew()
            while ($true) {
                $task = $source.ReadAsync($buf,0,$buf.Length)
                if (!$task.Wait(90000)) { throw 'Le serveur ne répond plus.' }
                $n=$task.GetAwaiter().GetResult()
                if (!$n) { break }
                $total += $n
                if ($total -gt 512MB) { throw 'Taille excessive.' }
                $output.Write($buf,0,$n)
                if ($clock.ElapsedMilliseconds -gt 270) {
                    $pct = if ($length -gt 0) { [Math]::Min(99,[int](100.0*$total/$length)) } else { -1 }
                    Send-Ox "$Label   ·   $([Math]::Round($total / 1MB)) Mo" $pct
                    $clock.Restart()
                }
            }
            if ($total -le 0 -or ($length -gt 0 -and $length -ne $total)) { throw 'Fichier incomplet.' }
            return
        } catch {
            if ($attempt -eq 3) { throw "Téléchargement impossible pour $Label. Vérifie la connexion puis réessaie." }
            Start-Sleep -Seconds $attempt
        } finally {
            foreach ($obj in $output,$source,$response,$client) { if ($null -ne $obj) { $obj.Dispose() } }
        }
    }
}
function Test-OxVisualCpp {
    foreach ($dll in 'msvcp140.dll','vcruntime140.dll','vcruntime140_1.dll') {
        $file = Join-Path ([Environment]::SystemDirectory) $dll
        if (![IO.File]::Exists($file)) { return $false }
        $v = [Diagnostics.FileVersionInfo]::GetVersionInfo($file)
        if ($v.FileMajorPart -lt 14 -or ($v.FileMajorPart -eq 14 -and $v.FileMinorPart -lt 50)) { return $false }
    }
    return $true
}
function Install-OxVisualCpp([string]$Stage) {
    if (Test-OxVisualCpp) { return }
    $installer=Join-Path $Stage 'vc_redist.x64.exe'
    Save-OxDownload 'https://aka.ms/vc14/vc_redist.x64.exe' $installer 'Visual C++ x64'
    Assert-OxSigner $installer 'Microsoft Corporation'
    $info = [Diagnostics.FileVersionInfo]::GetVersionInfo($installer)
    if ($info.ProductName -notmatch 'Visual C\+\+' -or $info.ProductName -notmatch '(x64|64-bit)') {
        throw 'Le fichier Microsoft ne correspond pas au composant Visual C++ x64.'
    }
    Send-Ox 'Termine la configuration de Visual C++ dans sa fenêtre.' -1
    $vc=Start-Process -FilePath $installer -ArgumentList @('/install','/norestart') -PassThru -Wait
    if ($vc.ExitCode -in 3010,1641) { throw 'Redémarre Windows après la mise à jour Visual C++, puis relance le jeu.' }
    if (!(Test-OxVisualCpp)) { throw 'Visual C++ x64 manque encore. Relance le jeu et termine son installation.' }
}
function Install-OxComponents([string]$Manifest,[string]$EngineDir,[bool]$UseCompat,[bool]$WithFG) {
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $prev = [Net.ServicePointManager]::SecurityProtocol
    $stage = Join-Path $EngineDir ('installation-' + [Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($stage)
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Send-Ox 'Vérification de Visual C++ x64' -1
        Install-OxVisualCpp $stage
        foreach ($g in ([IO.File]::ReadAllText($Manifest) | ConvertFrom-Json)) {
            if ($g.folder -eq 'mfg' -and (!$UseCompat -or !$WithFG)) { continue }
            if ($g.folder -eq 'streamline' -and !$WithFG) { continue }
            if ($g.dest -notin 'dlss','streamline','mfg','D3D12','.') { throw 'Dossier de composant inconnu.' }
            $dest = if ($g.dest -eq '.') { $EngineDir } else { Join-Path $EngineDir $g.dest }
            [void][IO.Directory]::CreateDirectory($dest)
            $archive=Join-Path $stage ($g.folder + '.zip')
            $zip=$null
            $label=($g.label -split ' \(')[0]
            Send-Ox "Vérification de $label" -1
            try {
                foreach ($item in $g.files) {
                    if ($item.name -notmatch '^[a-zA-Z0-9_-][a-zA-Z0-9_.-]+$') { throw 'Nom de composant incorrect.' }
                    $file = Join-Path $dest $item.name
                    if (Test-OxHash $file $item.hash) { continue }
                    # Réutiliser les composants de la V11.2 ou V11 après contrôle.
                    $copied=$false
                    foreach ($folder in 'bin-112-options','bin-112','bin') {
                        $old=Join-Path (Split-Path -Parent $EngineDir) $folder
                        if ($g.dest -ne '.') { $old=Join-Path $old $g.dest }
                        $old=Join-Path $old $item.name
                        if (Test-OxHash $old $item.hash) {
                            Copy-OxFile $old $file $item.hash
                            $copied=$true
                            break
                        }
                    }
                    if ($copied) { continue }
                    $part=Join-Path $stage $item.name
                    if ($g.archiveHash) {
                        if (!$zip) {
                            Save-OxDownload $g.url $archive $label
                            Send-Ox "Contrôle de $label" -1
                            if (!(Test-OxHash $archive $g.archiveHash)) { throw "Archive de $label non conforme. Installation interrompue." }
                            $zip=[IO.Compression.ZipFile]::OpenRead($archive)
                        }
                        $entry=$zip.GetEntry($item.source)
                        if (!$entry -or $entry.Length -gt 512MB) { throw "Fichier attendu absent de $label." }
                        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$part)
                    } else { Save-OxDownload ($g.url + '/' + $item.source) $part $label }
                    if (!(Test-OxHash $part $item.hash)) { throw "Empreinte incorrecte pour $($item.name). Installation interrompue." }
                    if ($g.signer -and $item.name -like '*.dll') { Assert-OxSigner $part $g.signer }
                    Move-OxFile $part $file
                }
            } finally { if ($zip) { $zip.Dispose() } }
        }
    } finally {
        [Net.ServicePointManager]::SecurityProtocol=$prev
        try { [IO.Directory]::Delete($stage,$true) } catch { }
    }
}
