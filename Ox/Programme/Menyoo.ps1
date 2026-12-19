# Larp by Ox • V11.3 • GPL-3.0-or-later
# The v4.3.2 installer selects bins/trainer/dxgi.dll for mode trainer + proxy mods.
# No DXGI proxy beside the engine. No installer, external script or add-on is executed.
function Assert-OxModFolders([string]$EngineDir) {
    $own=Join-Path $EngineDir 'mods'
    $dll=Join-Path $own 'MenyooDX12.dll'
    $dirs=@($own,(Join-Path (Split-Path -Parent $EngineDir) 'mods'),(Join-Path $env:LOCALAPPDATA 'larp/mods'))
    foreach ($dir in $dirs) {
        if (![IO.Directory]::Exists($dir)) { continue }
        foreach ($candidate in [IO.Directory]::GetFiles($dir)) {
            if ($candidate -ne $dll -and [IO.Path]::GetExtension($candidate) -in '.dll','.asi') {
                throw "Autre module détecté dans $dir. LARP le chargerait aussi. Décoche Menyoo ou déplace ce module avant de rejouer."
            }
        }
    }
}
function Install-OxMenyoo([string]$EngineDir) {
    $archiveHash='620e80f544ad0fcfaa282d35f8e83b953d7e61d698a405ad602a62ecbeba3722'
    $dllHash='cd62b47c3f780329649fc045089af793b22b687ebe02bd535e86f60348b6cc45'
    $url='https://github.com/joeplenty/menyoo-dx12/releases/download/v4.3.2/Menyoo-DX12-v4.3.2-Windows-x64.zip'
    $prefix='Menyoo-DX12-v4.3.2-Windows-x64/'
    $mods=Join-Path $EngineDir 'mods'
    $dll=Join-Path $mods 'MenyooDX12.dll'
    $stuff=Join-Path $mods 'menyooStuff'
    $userConfig=Join-Path $stuff 'menyooConfig.ini'
    $template=Join-Path $stuff 'menyooConfig.example.ini'
    $marker=Join-Path $stuff '.ox-trainer-4.3.2'
    $critical=@{
        'names.json'='4aa22dface2e8a80c078252446cadeee3637b076af6fc403b1d30eb5955a5bd7'
        'rvas.json'='b29d3bc20a58d21804fa5d2d83627c1f642623d41e16062832c62ab944906233'
        'languages/en-US.json'='74f24fb65b28f50187c44d9947e2de57ea84490923ff5951969195a394d8c7c5'
        'menyooConfig.example.ini'='7dc6ab2daad596d8e57aad189fbe5b542bf67a74d609cc9ea25f6d8eb14fa9df'
    }
    Send-Ox 'Vérification de Menyoo DX12 4.3.2 pour le jeu solo'
    Assert-OxModFolders $EngineDir
    $complete=([IO.File]::Exists($marker) -and (Test-OxHash $dll $dllHash))
    foreach ($file in $critical.Keys) {
        if (!(Test-OxHash (Join-Path $stuff $file) $critical[$file])) { $complete=$false }
    }
    if (!$complete) {
        Add-Type -AssemblyName System.IO.Compression
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $prev=[Net.ServicePointManager]::SecurityProtocol
        $stage=Join-Path $EngineDir ('ox-menu-'+[Guid]::NewGuid().ToString('N'))
        $zip=$null
        [void][IO.Directory]::CreateDirectory($stage)
        try {
            [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
            $archive=Join-Path $stage 'download.zip'
            Save-OxDownload $url $archive 'Menyoo DX12 4.3.2 (93 Mo)'
            if (!(Test-OxHash $archive $archiveHash)) { throw 'Archive Menyoo non conforme. Décoche Menyoo pour lancer sans le mod.' }
            Send-Ox 'Installation de Menyoo DX12 et des aperçus du menu'
            $zip=[IO.Compression.ZipFile]::OpenRead($archive)
            $lib=Join-Path $stage 'trainer.dll'
            [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry($prefix+'bins/trainer/dxgi.dll'),$lib)
            if (!(Test-OxHash $lib $dllHash)) { throw 'Module Menyoo non conforme.' }
            [void][IO.Directory]::CreateDirectory($stuff)
            if ([IO.File]::Exists($marker)) { [IO.File]::Delete($marker) }
            $assets=$prefix+'menyooStuff/'
            $part=Join-Path $stage 'asset.tmp'
            foreach ($e in $zip.Entries) {
                if ($e.FullName -ceq ($prefix+'LICENSE')) { $relative='LICENSE-Menyoo.txt' }
                elseif ($e.FullName.StartsWith($assets,[StringComparison]::Ordinal)) {
                    $relative=$e.FullName.Substring($assets.Length)
                    if ($relative -cnotmatch '^(?:menyooConfig\.example\.ini|version\.txt|(?:names|rvas)\.json|languages/[a-zA-Z-]+\.json|Cards/(?:(?:vehicles|weapons)/)?[a-zA-Z0-9_-]+\.(?:png|txt|json))$') { continue }
                } else { continue }
                $to=Join-Path $stuff $relative
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
                [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$part)
                Move-OxFile $part $to
            }
            foreach ($file in $critical.Keys) {
                if (!(Test-OxHash (Join-Path $stuff $file) $critical[$file])) { throw "Ressource Menyoo absente ou incorrecte • $file" }
            }
            [IO.File]::WriteAllText((Join-Path $stuff 'install_mode.txt'),'trainer',[Text.Encoding]::ASCII)
            Copy-OxFile $lib $dll $dllHash
            [IO.File]::WriteAllText($marker,$archiveHash,[Text.Encoding]::ASCII)
        } finally {
            if ($zip) { $zip.Dispose() }
            [Net.ServicePointManager]::SecurityProtocol=$prev
            if ([IO.Directory]::Exists($stage)) { [IO.Directory]::Delete($stage,$true) }
        }
    }
    # Carry over the old owner's hotkeys only. Never copy old plugins.
    $previous=Join-Path (Split-Path -Parent $EngineDir) 'bin-112-options/mods/menyooStuff/menyooConfig.ini'
    if (![IO.File]::Exists($userConfig) -and [IO.File]::Exists($previous)) {
        [IO.File]::Copy($previous,$userConfig,$false)
    }
    if ([IO.File]::Exists($userConfig)) { Repair-OxMenyooKey $userConfig } else {
        # F7 toggles the first-person camera in LARP. VK_INSERT = 45.
        $ini=[IO.File]::ReadAllText($template).Replace('open_key = 118','open_key = 45').Replace('detached_cam_hotkey = F9','detached_cam_hotkey = F4')
        [IO.File]::WriteAllText($userConfig,$ini,[Text.UTF8Encoding]::new($false))
    }
    if (!(Test-OxHash $dll $dllHash)) { throw 'Impossible de vérifier le module Menyoo.' }
}

# Preserve custom bindings. Old 11.2 Options installations inherited F9 from
# the trainer template. Menyoo accepts both symbolic and numeric VK codes.
function Repair-OxMenyooKey([string]$Config) {
    $old=[IO.File]::ReadAllText($Config,[Text.UTF8Encoding]::new($false,$true))
    $key='(?:detached_cam_hotkey(?:_vk)?|spooner_hotkey|f9_hotkey)'
    $rx="(?im)^([ \t]*$key[ \t]*=[ \t]*)(?:F9|120|0x78)(?=[ \t]*(?:[#;][^\r\n]*)?\r?$)"
    $otherF4=$old -match "(?im)^[ \t]*(?!$key[ \t]*=)[a-z0-9_]+[ \t]*=[ \t]*(F4|115|0x73)\b"
    $target=if ($otherF4) { 'NONE' } else { 'F4' }
    $new=[regex]::Replace($old,$rx,('${1}'+$target))
    if ($old -notmatch "(?im)^[ \t]*$key[ \t]*=") {
        $new=$old.TrimEnd([char[]]"`r`n")+"`r`n`r`n[freecam]`r`ndetached_cam_hotkey = $target`r`n"
    }
    if ($new -ceq $old) { return }
    $temp=$Config+'.'+[guid]::NewGuid().ToString('N')+'.part'
    $bak=$Config+'.avant-f9.bak'
    try {
        if (![IO.File]::Exists($bak)) { [IO.File]::Copy($Config,$bak) }
        [IO.File]::WriteAllText($temp,$new,[Text.UTF8Encoding]::new($false))
        Move-OxFile $temp $Config
        Send-Ox "F9 libérée pour Larp • caméra Menyoo $target"
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
