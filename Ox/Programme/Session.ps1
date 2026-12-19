# Larp by Ox • V11 • GPL-3.0-or-later
[CmdletBinding()]
param([ValidateSet('Jouer','Preparer')][string]$Action='Jouer',
      [ValidateSet(2,3)][int]$Factor=2,[ValidateSet(0,1)][int]$Compat=1,
      [ValidateSet(0,1)][int]$Faces=1, [ValidateSet(0,1)][int]$Lecture=1,
      [ValidateSet(0,1)][int]$Mesure=0, [ValidateSet(1080,1440)][int]$Hauteur=1080,
      [ValidateSet(0,1)][int]$PleinEcran=0, [ValidateSet(0,1)][int]$Menyoo=0,
      [ValidateSet(667,770,875,1000)][int]$Echelle=875,
      [ValidateRange(0,5)][int]$Nettete=2,
      [ValidateSet(0,3,4,5)][int]$Rendu=4,
      [ValidateSet(0,4,5,6)][int]$Lecteurs=0,
      [ValidateSet(0,192,384,512,768)][int]$CacheMo=0,
      [ValidateSet(-1,0,256,512,768,1024)][int]$PrelectureMo=-1)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
# A hidden Windows PowerShell process may have a pipe but no console code page.
$oxOut=[IO.StreamWriter]::new([Console]::OpenStandardOutput(),[Text.UTF8Encoding]::new($false))
$oxOut.AutoFlush=$true
function Send-Ox([string]$Text,[int]$Percent=-1,[string]$Kind='INFO') {
    $msg=$Text -replace '[\r\n\t|]',' '
    $oxOut.WriteLine("OX|$Kind|$Percent|$msg")
}
. (Join-Path $PSScriptRoot 'Installation.ps1')
. (Join-Path $PSScriptRoot 'Bilan.ps1')
. (Join-Path $PSScriptRoot 'Diagnostic.ps1')
. (Join-Path $PSScriptRoot 'Menyoo.ps1')
if ($Action -ne 'Jouer') { $Menyoo=0; $Mesure=0 }
$scaleText=@{667='0.667';770='0.77';875='0.875';1000='1'}[$Echelle]
$sharpText=@('off','0.1','0.2','0.3','0.4','0.5')[$Nettete]
$applied='Aucun profil transmis au moteur.'
$requestedSize=if ($Hauteur -eq 1440) { '2560x1440' } else { '1920x1080' }
$displayChoice=if ($PleinEcran) { 'borderless' } else { 'windowed' }
function Resolve-OxGame([string]$InputPath) {
    if (!$InputPath -or ![IO.Directory]::Exists($InputPath)) { throw 'Choisis le dossier de ton jeu, puis réessaie.' }
    $dir=[IO.Path]::GetFullPath($InputPath)
    $manifest=[IO.Path]::Combine($dir,'MicrosoftGame.config')
    $titlePath=$null
    if ([IO.File]::Exists($manifest)) {
        try {
            $opt=[Xml.XmlReaderSettings]::new()
            $opt.XmlResolver=$null
            $opt.DtdProcessing=[Xml.DtdProcessing]::Prohibit
            $opt.MaxCharactersInDocument=4194304
            $reader=[Xml.XmlReader]::Create($manifest,$opt)
            try {
                $doc=[Xml.XmlDocument]::new()
                $doc.XmlResolver=$null
                $doc.Load($reader)
                foreach ($entry in $doc.SelectNodes("//*[local-name()='Executable']")) {
                    $name=$entry.GetAttribute('Name')
                    if (!$name -or [IO.Path]::IsPathRooted($name) -or $name -notmatch '\.exe$') { continue }
                    $path=[IO.Path]::GetFullPath([IO.Path]::Combine($dir,$name))
                    if (!$path.StartsWith(($dir.TrimEnd([IO.Path]::DirectorySeparatorChar)+[IO.Path]::DirectorySeparatorChar),[StringComparison]::OrdinalIgnoreCase)) { continue }
                    if ([IO.File]::Exists($path)) { $titlePath=$path; break }
                }
            } finally { $reader.Dispose() }
        } catch { throw 'MicrosoftGame.config est illisible. Choisis le dossier du jeu complet.' }
    } else {
        $candidates=@([IO.Directory]::GetFiles($dir,'*.exe') | Where-Object { [IO.Path]::GetFileName($_) -notmatch '^(larp.*|unins.*|setup|launcher)\.exe$' })
        if ($candidates.Count -eq 1) { $titlePath=$candidates[0] }
    }
    if (!$titlePath -or [IO.Path]::GetFileName($titlePath) -match '^(larp.*|unins.*|setup|launcher)\.exe$') {
        throw 'Jeu introuvable. Choisis le dossier du jeu qui contient MicrosoftGame.config et son exécutable.'
    }
    $stream=[IO.File]::OpenRead($titlePath)
    try {
        if ($stream.ReadByte() -ne 77 -or $stream.ReadByte() -ne 90) { throw 'Le fichier du jeu ne semble pas être un exécutable lisible.' }
    } finally { $stream.Dispose() }
    return $titlePath
}
$homeDir=Join-Path $env:LOCALAPPDATA 'Larp by Ox/V11'
$engineDir=Join-Path $homeDir 'bin-113'
$trialCache=Join-Path $homeDir 'cache-112'
$variant=if ($Action -eq 'Preparer') { 'preparer' } elseif ($Factor -eq 3) { 'triple' } else { 'fluide' }
$sessionId='V11.3-'+$variant+'-'+(Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$phase='dossier'
$rc=1
$failure=$null
$held=$false
$gate=[Threading.Mutex]::new($false,'Local\LarpByOx-V11-Session')
try {
    try { $held=$gate.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held=$true }
    if (!$held) { throw 'Une autre session Larp by Ox est déjà ouverte.' }
    Send-Ox 'Vérification du dossier du jeu'
    $gamePath=$env:OX_GAME_DIR
    $validatedTitle=Resolve-OxGame $gamePath
    # Original launch.ps1 asks for this before loading its legacy first-EXE fallback.
    function Find-TitleExe([string]$Dir) { return $validatedTitle }
    [void][IO.Directory]::CreateDirectory($engineDir)
    $phase='moteur'
    Send-Ox 'Installation locale du moteur V11.3'
    $sourceBin=Join-Path $PSScriptRoot 'bin'
    $engineHash='63BB20A3E7356AFCFB80790C14D91D25C4ADF9D72F11029E6EC249DE268647F9'
    $engine=Join-Path $engineDir 'larp.exe'
    if (!(Test-OxHash (Join-Path $sourceBin 'larp.exe') $engineHash)) { throw 'Moteur 11.3 manquant ou modifié. Extrais le ZIP complet.' }
    Copy-OxFile (Join-Path $sourceBin 'larp.exe') $engine $engineHash
    if (!(Test-OxHash $engine $engineHash)) { throw 'Moteur 11.3 non vérifié.' }
    foreach ($item in 'setup.ps1','gamesettings.ps1','tracks.ps1','settings-template.ini','launch.ps1','shader_tune_table.json') {
        Copy-OxFile (Join-Path $sourceBin $item) (Join-Path $engineDir $item)
    }
    foreach ($name in 'options.ini','bindings.ini') {
        $p=Join-Path $homeDir $name
        if (![IO.File]::Exists($p)) { Copy-OxFile (Join-Path $PSScriptRoot $name) $p }
    }
    [IO.File]::WriteAllText((Join-Path $homeDir 'jeu-options-112.txt'),$gamePath,[Text.Encoding]::UTF8)
    $data=Join-Path $homeDir 'data/7952987A'
    [void][IO.Directory]::CreateDirectory($data)
    $settings=Join-Path $data 'settings.ini'
    if (![IO.File]::Exists($settings)) { Copy-OxFile (Join-Path $PSScriptRoot 'Reglages.ini') $settings }
    $phase='composants'
    $play=($Action -eq 'Jouer')
    Install-OxComponents (Join-Path $PSScriptRoot 'Composants.json') $engineDir ($Compat -eq 1) $play
    if ($Menyoo) {
        $phase='menyoo'
        Install-OxMenyoo $engineDir
    }
    # Reprendre le catalogue du titre et la liste des lectures, sans copier les
    # compilations du pilote, les shaders traduits ou les sauvegardes.
    $phase='cache'
    $env:LARP_CACHE_DIR=$trialCache
    [void][IO.Directory]::CreateDirectory($trialCache)
    $known=Join-Path $env:LOCALAPPDATA 'larp-epoch3-frontier/cache-v06'
    if (![IO.File]::Exists((Join-Path $known 'pipelines/created-pipelines.bin'))) { $known=Join-Path $homeDir 'cache-v06' }
    foreach ($folder in 'pipelines','shadow-v11') {
        $dst=Join-Path $trialCache $folder
        $src=Join-Path $known $folder
        if ([IO.Directory]::Exists($dst) -or ![IO.Directory]::Exists($src)) { continue }
        $tmp=$dst+'.'+[Guid]::NewGuid().ToString('N')+'.part'
        try {
            [void][IO.Directory]::CreateDirectory($tmp)
            $names=if ($folder -eq 'pipelines') { @('created-pipelines.bin','created-shaders.bin','drawn-pipelines.txt','quad-pipelines.txt','dispatched-compute.txt') } else { 'archives.v1' }
            if ($folder -eq 'pipelines') {
                foreach($name in 'created-pipelines.bin','created-shaders.bin') {
                    if (![IO.File]::Exists((Join-Path $src $name))) { throw 'Catalogue incomplet' }
                }
            }
            foreach($name in $names) {
                $saved=Join-Path $src $name
                if ([IO.File]::Exists($saved)) { [IO.File]::Copy($saved,(Join-Path $tmp $name)) }
            }
            [IO.Directory]::Move($tmp,$dst)
        } catch { Send-Ox 'Le moteur créera ses propres données de cache.' }
        finally { if ([IO.Directory]::Exists($tmp)) { [IO.Directory]::Delete($tmp,$true) } }
    }
    $phase='profil'
    $profileVars=[ordered]@{}
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'V11.ini'))) {
        if ($line -cmatch '^(LARP_[A-Z0-9_]+)=(.+)$') { $profileVars[$Matches[1]]=$Matches[2] }
    }
    $profileVars.LARP_RESOLUTION=$requestedSize
    $profileVars.LARP_DISPLAY_MODE=$displayChoice
    $profileVars.LARP_NO_MODS=[string](1-$Menyoo)
    $profileVars.LARP_DLSS_PATH=Join-Path $engineDir 'dlss'
    if ($play) {
        $profileVars.LARP_FRAME_GENERATION="$($Factor)x"
        $profileVars.LARP_STREAMLINE_DIR=Join-Path $engineDir 'streamline'
        $profileVars.LARP_AUDIO_SPATIAL_PCM='1'
        $profileVars.LARP_MFG_UNLOCKER=[string]$Compat
        if ($Compat -eq 1) { $profileVars.LARP_MFG_UNLOCKER_DLL=Join-Path $engineDir 'mfg/MFGUnlocker.dll' }
    } else {
        $profileVars.LARP_SHADOW_READ_PAIR='0'
        $profileVars.LARP_PRELOAD='1'
        $profileVars.LARP_PRELOAD_FLUSH_S='180'
        $profileVars.LARP_FRAME_GENERATION='off'
        $profileVars.LARP_FG_BACKEND='ngx'
    }
    $free=0L
    try {
        $free=[long]((Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).FreePhysicalMemory/1024)
        if ($free -ge 18432) { $profileVars.LARP_DSTORAGE_STAGING_MB='64' }
    } catch { }
    # Les masques Wave32 sont intégrés au moteur. Le test visuel est indépendant.
    $profileVars.LARP_HAIR_TILE_SHADOWS='on'
    $profileVars.LARP_TILED_SHADOWS='pairs'
    $profileVars.LARP_HAIR_SHADOWS='pairs'
    $profileVars.LARP_SHADER_REPLACE='off'
    if ($Faces -eq 1) { $profileVars.LARP_SHADER_REPLACE=Join-Path $PSScriptRoot 'Ombres' }
    $profileVars.LARP_CACHE_DIR=$trialCache
    $profileVars.LARP_PIPELINE_CACHE_DIR=Join-Path $trialCache 'pipelines'
    # Keep the look of the 11.2 profile unless the user chooses another scale.
    $profileVars.LARP_UPSCALER_SCALE=$scaleText
    $profileVars.LARP_SHARPENING=$sharpText
    $profileVars.LARP_SHADOW_ELASTIC='0'
    $profileVars.LARP_SHADOW_RELIEF='0'
    $profileVars.LARP_SHADOW_AHEAD='0'
    $profileVars.LARP_SUBRENDER_CAP='0'
    $profileVars.LARP_INFLATE_STATS='0'
    $profileVars.LARP_INFLATE_CACHE_MB='0'
    $profileVars.LARP_CARD_TIMES='0'
    if ($play) {
        # The cache and preheat have different lifetimes. Limit both on small VMs.
        $cacheLimit=if ($free -ge 18432) { 768 } elseif ($free -ge 14336) { 384 } elseif ($free -ge 8192) { 192 } else { 0 }
        $target=if ($CacheMo) { $CacheMo } else { 512 }
        $profileVars.LARP_INFLATE_CACHE_MB=[string][Math]::Min([int]$cacheLimit,[int]$target)
        $profileVars.LARP_SUBRENDER_CAP=[string]$Rendu
        $profileVars.LARP_CARD_TIMES=[string]$Mesure
        $room=($free -ge 16384 -and [Environment]::ProcessorCount -ge 8)
        if ($room -and $Lecteurs -eq 0) {
            $profileVars.LARP_SHADOW_ELASTIC='1'
            $profileVars.LARP_SHADOW_RELIEF='1'
        } elseif ($room -and $Lecteurs -gt 0) {
            $profileVars.LARP_DSTORAGE_WORKERS=[string]$Lecteurs
        }
        if ($Lecture) {
            $profileVars.LARP_SHADOW_AHEAD='1'
            $profileVars.LARP_INFLATE_STATS='1'
            $aheadLimit=if ($free -ge 18432) { 1024 } elseif ($free -ge 14336) { 768 } elseif ($free -ge 8192) { 256 } else { 0 }
            $target=if ($PrelectureMo -lt 0) { 768 } else { $PrelectureMo }
            $profileVars.LARP_SHADOW_PREHEAT_MB=[string][Math]::Min([int]$aheadLimit,[int]$target)
        }
    }
    $applied="Lecteurs $($profileVars.LARP_DSTORAGE_WORKERS) | adaptatif $($profileVars.LARP_SHADOW_ELASTIC) | cache $($profileVars.LARP_INFLATE_CACHE_MB) Mo | prélecture $($profileVars.LARP_SHADOW_PREHEAT_MB) Mo | plafond rendu $($profileVars.LARP_SUBRENDER_CAP)"
    Send-Ox $applied
    $overridePath=Join-Path $homeDir 'env.ini'
    if ([IO.File]::Exists($overridePath)) {
        foreach ($row in [IO.File]::ReadAllLines($overridePath)) {
            if ($row -match '^\s*(LARP_[A-Z0-9_]+)\s*=' -and ($profileVars.Contains($Matches[1]) -or $Matches[1] -in 'LARP_SHADER_TUNE_JSON','LARP_INFLATE_STATS')) {
                Send-Ox 'env.ini détecté. Les réglages du lanceur sont prioritaires pour les options affichées.'
                break
            }
        }
    }
    $temp=Join-Path $homeDir ($sessionId+'.ini')
    $entries=@($profileVars.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" })
    [IO.File]::WriteAllLines($temp,[string[]]$entries,[Text.Encoding]::UTF8)
    $env:LARP_CPU_VARIANT='x86-64-v3'
    $phase='execution'
    Send-Ox $sessionId 0 'RUN'
    Send-Ox 'Préparation du lancement et des caches'
    Push-Location -LiteralPath $homeDir
    try {
        & (Join-Path $engineDir 'launch.ps1') -DataRoot $homeDir -ToolEnv $temp -LogName $sessionId -NoAutoPreset -OxMenyoo $Menyoo -OxResolution $requestedSize -OxDisplay $displayChoice
        $rc=[int]$LASTEXITCODE
    } finally {
        Pop-Location
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
    if ($rc -in 0x4E4F4350,-1073741795) { $failure="Instruction processeur indisponible ou invalide. Vérifie la prise en charge de x86-64-v3 et AVX2. Code $rc." }
    elseif ($rc -eq -1073741515) { $failure="Une DLL manque au démarrage. Vérifie les composants Windows et Visual C++ x64. Code $rc." }
    elseif ($rc -ne 0) { $failure="Le moteur a renvoyé le code $rc. Consulte le journal local ou exporte le diagnostic." }
    elseif (![IO.File]::Exists((Join-Path $homeDir "logs/$sessionId.log"))) { $failure='Le moteur a quitté sans laisser de journal.'; $rc=2 }
} catch {
    $failure=$_.Exception.Message
    if ($rc -eq 0) { $rc=1 }
} finally {
    if ($held) {
        try {
            Send-Ox 'Création du diagnostic local'
            $diag=New-OxDiagnostic $homeDir $sessionId $variant $rc $phase $Factor $Compat $Faces $Lecture $Mesure $requestedSize $displayChoice $Menyoo $applied $Echelle $sharpText
            Send-Ox $sessionId 0 'ZIP'
            if (!$failure) {
                if ($variant -eq 'preparer') {
                    if ($diag.Preload) { Send-Ox 'Pipelines connus préparés. Tu peux jouer.' 100 'OK' }
                    else { $failure='Fin de la préparation non confirmée. Consulte le journal local.'; $rc=3 }
                } elseif ($diag.Seen -gt 0) {
                    Send-Ox "Session terminée. DLSS ×$Factor observé par Streamline." 100 'OK'
                } else { Send-Ox "Session terminée. DLSS ×$Factor non confirmé dans le journal." 100 'OK' }
            }
        } catch {
            if (!$failure) { $failure='Le jeu est fermé, mais le diagnostic est indisponible.'; $rc=4 }
        }
        $gate.ReleaseMutex()
    }
    $gate.Dispose()
}
if ($failure) { Send-Ox $failure 0 'ERR' }
exit $rc
