# Larp by Ox • V11 • GPL-3.0-or-later
[CmdletBinding()]
param([ValidateSet('Jouer','Preparer')][string]$Action='Jouer',
      [ValidateSet(2,3)][int]$Factor=2,[ValidateSet(0,1)][int]$Compat=1)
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
$engineDir=Join-Path $homeDir 'bin'
$variant=if ($Action -eq 'Preparer') { 'preparer' } elseif ($Factor -eq 3) { 'triple' } else { 'fluide' }
$sessionId='V11-'+$variant+'-'+(Get-Date -Format 'yyyyMMdd-HHmmss-fff')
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
    Send-Ox 'Contrôle du moteur V11'
    $sourceBin=Join-Path $PSScriptRoot 'bin'
    $engineHash='6E78785669DBF13608DD1B68E68F9D1C562995EC259EE61982F97FC9B3D2B696'
    Copy-OxFile (Join-Path $sourceBin 'larp.exe') (Join-Path $engineDir 'larp.exe') $engineHash
    foreach ($item in 'setup.ps1','gamesettings.ps1','tracks.ps1','settings-template.ini','launch.ps1','shader_tune_table.json') {
        Copy-OxFile (Join-Path $sourceBin $item) (Join-Path $engineDir $item)
    }
    foreach ($name in 'options.ini','bindings.ini') {
        $p=Join-Path $homeDir $name
        if (![IO.File]::Exists($p)) { Copy-OxFile (Join-Path $PSScriptRoot $name) $p }
    }
    [IO.File]::WriteAllText((Join-Path $homeDir 'game-dir.txt'),$gamePath,[Text.Encoding]::UTF8)
    $data=Join-Path $homeDir 'data/7952987A'
    [void][IO.Directory]::CreateDirectory($data)
    $settings=Join-Path $data 'settings.ini'
    if (![IO.File]::Exists($settings)) { Copy-OxFile (Join-Path $PSScriptRoot 'Reglages.ini') $settings }
    $phase='composants'
    $play=($Action -eq 'Jouer')
    Install-OxComponents (Join-Path $PSScriptRoot 'Composants.json') $engineDir ($Compat -eq 1) $play
    $phase='profil'
    $profileVars=[ordered]@{}
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'V11.ini'))) {
        if ($line -cmatch '^(LARP_[A-Z0-9_]+)=(.+)$') { $profileVars[$Matches[1]]=$Matches[2] }
    }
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
    try {
        $free=[long]((Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).FreePhysicalMemory/1024)
        if ($free -ge 18432) { $profileVars.LARP_INFLATE_CACHE_MB='384'; $profileVars.LARP_DSTORAGE_STAGING_MB='64' }
    } catch { }
    $temp=Join-Path $homeDir ($sessionId+'.ini')
    $entries=@($profileVars.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" })
    [IO.File]::WriteAllLines($temp,[string[]]$entries,[Text.Encoding]::UTF8)
    $env:LARP_CPU_VARIANT='x86-64-v3'
    $phase='execution'
    Send-Ox $sessionId 0 'RUN'
    Send-Ox 'Préparation des shaders et des pipelines'
    Push-Location -LiteralPath $homeDir
    try {
        & (Join-Path $engineDir 'launch.ps1') -DataRoot $homeDir -ToolEnv $temp -LogName $sessionId -NoAutoPreset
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
            $diag=New-OxDiagnostic $homeDir $sessionId $variant $rc $phase $Factor $Compat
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
