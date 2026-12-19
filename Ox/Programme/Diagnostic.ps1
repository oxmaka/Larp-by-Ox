# Larp by Ox • V11 • GPL-3.0-or-later
# Only numeric telemetry, fixed messages, codes, system specs. Never include a raw log.
function New-OxDiagnostic([string]$HomeDir,[string]$SessionId,[string]$Variant,[int]$ExitValue,[string]$Phase,[int]$Factor,[int]$Compat,[int]$Faces=0,[int]$Lecture=0,[int]$Mesure=0,[string]$Size='1920x1080',[string]$DisplayChoice='windowed',[int]$Menyoo=0,[string]$Applied='',[int]$Echelle=875,[string]$SharpText='0.2') {
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $diag=Join-Path $HomeDir 'Diagnostics'
    $logs=Join-Path $HomeDir 'logs'
    $stage=Join-Path $diag ([Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($stage)
    $log=Join-Path $logs "$SessionId.log"
    $zipOut=Join-Path $diag "$SessionId.zip"
    $tmpZip=$zipOut+'.tmp'
    try {
        $os=[Environment]::OSVersion.Version
        $lines=@(
            'Larp by Ox  •  V11.3  •  moteur V11.3 / LARP 0.6.3',
            "Options sélectionnées | ombres $Faces | chargement $Lecture | mesure GPU $Mesure | 1 oui, 0 non",
            'La préparation seule ne lance ni la prélecture des archives ni le chronométrage GPU.',
            "Session $SessionId | phase $Phase | code $ExitValue",
            "Sortie demandée $Size | affichage $DisplayChoice | Menyoo DX12 solo demandé $Menyoo",
            "$Applied",
            "Échelle demandée $Echelle / 1000 | netteté $SharpText",
            "Mode $Variant | multiplicateur demandé $Factor | compatibilité MFG $Compat",
            "Windows $os | processeurs logiques $([Environment]::ProcessorCount)"
        )
        try {
            $mem=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
            $lines+="RAM $([Math]::Round($mem.TotalPhysicalMemory/1GB,1)) Go"
            foreach ($adapter in Get-CimInstance Win32_VideoController -ErrorAction Stop) {
                if ($adapter.Name -match '^(NVIDIA|AMD|Intel)[a-zA-Z0-9 .()_-]{2,85}$' -and $adapter.DriverVersion -match '^\d+(\.\d+){1,4}$') {
                    $lines+="GPU $($adapter.Name) | pilote $($adapter.DriverVersion)"
                }
            }
        } catch { }
        $fg=$more=0L
        $okPreload=$false
        if ([IO.File]::Exists($log)) {
            if ($Variant -in 'fluide','triple') {
                try { Write-ReportV11 -Path $log -Report (Join-Path $stage 'Bilan.txt') -Mode $Variant -HairTiles 1 -WantedOutput $Size -RenderScale $Echelle -WantedSharp $SharpText }
                catch { $lines+='Bilan détaillé indisponible.' }
            }
            $recorders='non confirmé'
            $menuSeen='non confirmé'
            $borderSeen='non confirmé'
            $errorCounts=@{}
            $slow=$fence=$pace=$feedback=$align=$advice=$devmode=$tuneFailed=$configIgnore=0
            $reuse='non mesurée'
            $flag112=$false
            $readDx='non signalé'
            $refusedDx=0
            $vram=0
            $maxVram=0

            foreach ($raw in [IO.File]::ReadLines($log)) {
                $row=$raw -replace '\x1b\[[0-9;]*m',''
                if ($row -match 'recording thread count threads=(\d{1,2})\b') { $recorders=$Matches[1] }
                if ($row -match 'Mod MenyooDX12 loaded \(|mod loaded.*mod_name="?MenyooDX12\b') { $menuSeen='chargé' }
                if ($row -match 'Mod MenyooDX12 did not load|mod failed to load.*mod_name="?MenyooDX12\b') { $menuSeen='échec de chargement' }
                if ($row -match 'display mode: borderless fullscreen queued') { $borderSeen='demandé par le moteur' }
                if ($row -match 'Shadow V11 sl ((?:\d{1,15} ){7}\d{1,15})\s*$') {
                    $parts=$Matches[1].Split(' ')
                    if ($Factor -eq 2) { $fg+=[long]$parts[2] }
                    $more+=[long]$parts[3]
                }
                if ($Factor -eq 3 -and $row -match 'Shadow V11 extra \d{1,15} (\d{1,15})(?: \d{1,15}){3}\s*$') { $fg+=[long]$Matches[1] }
                if ($row -match 'preload done, leaving' -and $row -match '\bblobs_not_written=0\b' -and $row -match '\bpack_flushed=true\b') { $okPreload=$true }
                if ($row -match 'dstorage: zlib reuse requests=(\d+) memory=(\d+) hits=(\d+) reused_mb=(\d+)') {
                    $reuse="requêtes $($Matches[1]) dont en mémoire $($Matches[2]) | succès $($Matches[3]) | Mio réutilisés $($Matches[4])"
                }
                if ($row -match "card's own in use (\d{1,8}) MB of a budget of (\d{1,8}) MB" -and [int]$Matches[1] -gt $vram) {
                    $vram=[int]$Matches[1]
                    $maxVram=[int]$Matches[2]
                }
                if ($row.Contains('Ox 11.2 engine, wave32 shadow mask path available')) { $flag112=$true }
                if ($row -match 'shader replacements: folder read .*?\busable=(\d+)\b.*?\brefused=(\d+)\b') { $readDx="acceptés $($Matches[1]) | refusés $($Matches[2])" }
                if ($row.Contains('shader replacements: off')) { $readDx='désactivé' }
                if ($row -match 'shader replacement.*(refused|skipped|left out)') { $refusedDx++ }
                if ($row -match 'larp-shader: (failed to (read|parse)|ignoring shader override)') { $tuneFailed++; continue }
                if ($row -match 'upscaler_mode .*ignored') { $configIgnore++; continue }
                if ($row -match 'MFG Unlocker .*often make.*0xBAD00004') { $advice++; continue }
                if ($row -match 'SetBackgroundProcessingMode.*Developer Mode required') { $devmode++; continue }
                if ($row -match 'WARN streamline:') {
                    if ($row -match 'Frame rate over 100\.00ms') { $slow++; continue }
                    if ($row -match "Wait on gpu fence(?: in '[^']{1,160}')? timed out") { $fence++; continue }
                    if ($row -match 'pacer is skipping') { $pace++; continue }
                    if ($row -match 'FC feedback') { $feedback++; continue }
                    if ($row -match 'unsupported alignment') { $align++; continue }
                }
                if ($row -match '\b(ERROR|WARN|failed|HRESULT|device removed)\b') {
                    $key=if ($row -match 'indirect execution: dropped') { 'Commande graphique indirecte écartée' }
                      elseif ($row -match 'pipeline blobs: one creation from its blob took over') { 'Création depuis le cache supérieure à 100 ms' }
                      elseif ($row -match '(?:HRESULT[= :]+|code[= :]+|error[= :]+|\()(0x[89a-f][a-f0-9]{7})\b') { $Matches[1] }
                      elseif ($row -match 'device removed|device hung') { 'DXGI' }
                      elseif ($row -match 'DLSS|Streamline|MFG Unlocker') { 'DLSS' }
                      elseif ($row -match 'pipeline|shader') { 'Pipelines et shaders' }
                      elseif ($row -match 'ds[tT]orage') { 'DirectStorage' } else { 'Autre' }
                    $errorCounts[$key]++
                }
            }
            $lines+="Threads de préparation du rendu observés | $recorders"
            if ($Menyoo -or $menuSeen -ne 'non confirmé') { $lines+="Module Menyoo DX12 | $menuSeen" }
            if ($DisplayChoice -eq 'borderless') { $lines+="Plein écran sans bordure | $borderSeen" }
            if ($Factor -eq 3 -and $more -lt $fg) { $fg=0L }
            if ($Variant -eq 'preparer') { $lines+="Préparation du cache confirmée $okPreload" }
            else { $lines+="Retours Streamline du facteur demandé $fg" }
            $lines+="Base Wave32 de la 11.2 identifiée $flag112 | fichier de calcul des ombres $readDx | avertissements de remplacement $refusedDx"
            $lines+="Streamline | images au-delà de 100 ms signalées $slow | délais GPU dépassés $fence | images sautées signalées $pace"
            $lines+="Streamline | ajustements d’alignement $align | retours de cadence $feedback"
            $lines+="Notes de compatibilité | avertissement générique MFG $advice | option de développement indisponible $devmode"
            $lines+="Lecture de table signalée en échec $tuneFailed | valeur d’échelle ignorée dans le fichier de réglages $configIgnore"
            $lines+="Réutilisation zlib, dernier relevé | $reuse"
            if ($vram) { $lines+="Mémoire vidéo dédiée | maximum relevé $vram Mo sur un budget de $maxVram Mo" }
            foreach($key in ($errorCounts.Keys | Sort-Object)) { $lines+="Alertes et erreurs $key = $($errorCounts[$key])" }
        } else { $lines+='Aucun journal du moteur pour cet essai.' }
        [IO.File]::WriteAllLines((Join-Path $stage 'Session.txt'),[string[]]$lines,[Text.Encoding]::UTF8)
        [IO.Compression.ZipFile]::CreateFromDirectory($stage,$tmpZip)
        Move-OxFile $tmpZip $zipOut
        return [pscustomobject]@{ Seen=$fg; Preload=$okPreload; Zip=$zipOut }
    } finally {
        if ([IO.Directory]::Exists($stage)) { [IO.Directory]::Delete($stage,$true) }
        if ([IO.File]::Exists($tmpZip)) { [IO.File]::Delete($tmpZip) }
    }
}
