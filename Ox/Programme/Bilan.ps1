# Ce résumé local ne reprend que des valeurs attendues et des horodatages.
function Write-ReportV11([string]$Path, [string]$Report, [string]$Mode, [int]$HairTiles=1,[string]$WantedOutput='1920x1080',[int]$RenderScale=875,[string]$WantedSharp='0.2') {
    $rows = New-Object 'System.Collections.Generic.List[string]'
    $frames = New-Object 'System.Collections.Generic.List[string]'
    $flags = New-Object 'System.Collections.Generic.List[string]'
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $fair = $watch = $dlss = $size = $prio = '?'
    $cap = 'non observée'
    $names = @('simulation','image de base','cadence audio','sortie spatiale','présentation DXGI')
    $flow = '?'
    $pso = $newPso = $made = $learned = $textures = $blur = $sharp = $scale = '?'
    $warm = 'aucune mesure'
    $loadWindows=0L
    $ioTotal=0L
    $ioPeak=0L
    $ioWindows=0L
    $slowFrames=0L
    $batch = $threads = $extra = $perf = '?'
    $details = New-Object 'System.Collections.Generic.List[string]'
    $countIO = $peakPause = 0L
    [long[]]$add = [long[]]::new(11)
    $disk = ''
    $fall = 'aucun signalé'
    $earlyN = $earlyQ = $earlyReads = $earlyMain = $earlyErrors = $bigQ = $waitingQ = 0L
    $world = $ui = $other = $unsure = $live = $covered = $bothWorld = $bothLive = $bothUI = $bothOther = 0
    $worldRuns = $longest = $current = $cameraTime = $cameraBase = $cameraDx = 0L
    $summaryIO = New-Object 'System.Collections.Generic.List[string]'
    [long[]]$sumIO = [long[]]::new(47)
    [long[]]$peakIO = [long[]]::new(47)
    $adapt = $requested = $seen = '?'
    $grain = $refl = $vol = '?'
    $gpuRows = New-Object 'System.Collections.Generic.List[string]'
    $leaders = New-Object 'System.Collections.Generic.List[string]'
    $gpuZones = New-Object 'System.Collections.Generic.List[string]'
    $gpuLong = $slowPlay = $slowPlayRun = $maxSlowRun = 0L
    $gap100=$gap200=$gapPeak=$queueSlow=$queuePeak=0L
    $playTime = $playFrames = $playN = $playHigh = $playCpu = $worldBig = 0L
    $worstEnd = '-'
    $wantMode = @{667='0.667';770='0.77';875='0.875';1000='1'}[$RenderScale]
    $elastic='non détecté'
    $wantQuality = '2'
    $wantSize = if ($WantedOutput -eq '2560x1440') { '^2240x1264 vers 2560x1440$' } else { '^1680x944 vers 1920x1080$' }
    $wantType = @{667='DLSS 66,7 %';770='DLSS 77 %';875='DLSS 87,5 %';1000='DLSS 100 %'}[$RenderScale]
    $expected = if ($Mode -eq 'triple') { 'DLSS 3x' } elseif ($Mode -eq 'testsans') { 'off' } else { 'DLSS 2x' }
    $withFg = $expected -ne 'off'
    $screen = $soft = $sun = $tiles = $resident = $startup = '?'
    $slowPso = New-Object 'System.Collections.Generic.List[string]'
    $hairGpu = New-Object 'System.Collections.Generic.List[string]'
    $extraRows = New-Object 'System.Collections.Generic.List[string]'
    $triple = $threeLate = $advanced = $canceled = $used = 0L
    $shadows112 = New-Object 'System.Collections.Generic.List[string]'
    $hairMax = 0.0
    $reserve = $mfg = '?'
    [long[]]$sl = [long[]]::new(8)
    $slLate = $slIntervals = 0L
    $slRows = New-Object 'System.Collections.Generic.List[string]'
    $msTotal = $baseFrames = $dxFrames = $generated = $anyGen = $cpu95 = $cpuValid = $eco = 0L
    $cam = $still = $pcm = $mute = $both = 0L
    $events = New-Object 'System.Collections.Generic.List[string]'
    [long[]]$active = @(0,0,0,0,0)
    [long[]]$maxima = @(0,0,0,0,0)
    [long[]]$above = @(0,0,0,0,0)
    $longWake = $late = $usable = $slow = $invalid = 0
    $tz = $null
    foreach ($z in 'Romance Standard Time','Europe/Paris') {
        try { $tz = [TimeZoneInfo]::FindSystemTimeZoneById($z); break } catch {}
    }
    $zone = if ($tz) { 'Paris' } else { 'UTC' }
    $style = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
    foreach ($raw in [IO.File]::ReadLines($Path)) {
        if ($raw -notmatch 'hair tile shadows|shadow_soft_shadows held|a draw or dispatch waited|MFG Unlocker|fps, |LARP_CARD_TIMES|first settings apply|fixed by the environment|pso_wait_ms_sum|every queued one is made|v11beat|Shadow V11|title-main identified|times between presents|DLSS: feature made|output size this run|frame generation by|frame generation off|frame generation: on|DLSS Frame Generation switched') { continue }
        $line = $raw -replace '\x1b\[[0-9;]*m',''
        if ($line -match 'Shadow V11 grain active=(true|false)') { $grain=$Matches[1]; continue }
        if ($line -match 'Shadow V11 extra ((?:\d{1,15} ){4}\d{1,15})\s*$') {
            $values = $Matches[1]
            [long[]]$ex = $values.Split(' ')
            $extraRows.Add($values)
            $triple += $ex[1]
            if ($ex[0] -ge 180000) { $threeLate += $ex[1] }
            $advanced += $ex[2]
            $canceled += $ex[3]
            $used += $ex[4]
            continue
        }
        if ($line -match 'Shadow V11 pso target=(deferred|live|failed) startup=(true|false)') {
            $resident=$Matches[1]; $startup=$Matches[2]; continue
        }
        if ($line.Contains('hair tile shadows left as the title')) { $tiles='jeu'; continue }
        if ($line.Contains('hair in the hair tile shadows')) { $tiles='LARP'; continue }
        if ($line.Contains('shadow_soft_shadows held at Low')) { $soft='low'; continue }
        if ($line.Contains('first settings apply')) {
            if ($line -match '\bdirectional_screen_space_shadow_quality ([0-3]) ') { $screen=$Matches[1] }
            if ($line -match '\brt_directional_shadows (low|medium|high|ultra) ') { $sun=$Matches[1] }
            if ($soft -eq '?' -and $line -match '\bshadow_soft_shadows (low|medium|high|ultra) ') { $soft=$Matches[1] }
            if ($line -match '\breflection_quality (low|medium|high|ultra) ') { $refl=$Matches[1] }
            if ($line -match 'volumetrics_raymarch_resolution_unclamped (on|off) ') { $vol=$Matches[1] }
            continue
        }
        if ($line -match 'fixed by the environment: (.*)$') {
            $forced = $Matches[1]
            if ($forced -match 'texture_detail=(full|[012]|[12] levels? down) \(LARP_TEXTURE_DETAIL\)') { $textures=$Matches[1] }
            if ($forced -match 'motion_blur=(off|on|[01]) \(LARP_SHADOW_MOTION_BLUR\)') { $blur=$Matches[1] }
            if ($forced -match 'upscaler_sharpening=(off|[0-9.]+) \(LARP_SHARPENING\)') { $sharp=$Matches[1] }
            if ($forced -match 'upscaler_mode=([a-z0-9. ]+) \(LARP_UPSCALER_SCALE\)') { $scale=$Matches[1] }
            continue
        }
        if ($line -match '"pso_wait_ms_sum":\s*(\d+(?:\.\d+)?)') { $pso=$Matches[1]; continue }
        if ($line.Contains('every queued one is made')) {
            if ($line -match '\bmade=(\d+)') { $made=$Matches[1] }
            if ($line -match 'created_without_blob=(\d+)') { $newPso=$Matches[1] }
            continue
        }
        if ($line -match 'MFG Unlocker (loaded|active via)') { $mfg='chargé'; continue }
        if ($line -match 'MFG Unlocker (failed to load|did not load)') { $mfg='échec'; continue }
        if ($line -match 'Shadow V11\.3 storage elastic reserves=([0-2])') { $elastic=$Matches[1]; continue }
        if ($line -match 'Shadow V11 storage workers=(\d+)(?: reserve=(true|false))?') {
            $threads=$Matches[1]
            if ($Matches[2]) { $reserve=$Matches[2] }
            continue
        }
        if ($line -match 'Shadow V11 sl ((?:\d{1,15} ){7}\d{1,15})\s*$') {
            $values = $Matches[1]
            [long[]]$slSample = $values.Split(' ')
            $slRows.Add($values)
            $slIntervals++
            for ($k=1; $k -le 7; $k++) { $sl[$k] += $slSample[$k] }
            if ($slSample[0] -ge 180000) { $slLate += $slSample[2] }
            continue
        }
        if ($line -match 'Shadow V11 reads batch=(true|false) extra=(\d+)') {
            $batch=$Matches[1]; $extra=$Matches[2]; continue
        }
        if ($line -match 'Shadow V11 io ((?:\d{1,15} ){10}\d{1,15})\s*$') {
            $values = $Matches[1]
            [long[]]$x = $values.Split(' ')
            $details.Add($values)
            $ioWindows++
            $ioTotal+=$x[8]
            if ($x[9] -gt $ioPeak) { $ioPeak=$x[9] }
            if ($x[0] -ge 180000) {
                $countIO++
                for ($j=1; $j -le 10; $j++) { $add[$j] += $x[$j] }
                if ($x[9] -gt $peakPause) { $peakPause=$x[9] }
            }
            continue
        }
        if ($line -match 'Shadow V11 archive preheat bytes=(\d+) ms=(\d+) hints=(\d+)') {
            $warm = "$($Matches[1]) octets en $($Matches[2]) ms pour $($Matches[3]) blocs référencés"
            continue
        }
        if ($line -match 'Shadow V11 archive profile saved blocks=(\d+)') { $learned=$Matches[1]; continue }
        if ($line -match 'Shadow V11 archive volume=(ssd|seek|unknown) pair=(true|false)') {
            $disk += "$($Matches[1]) paire=$($Matches[2]) "
            continue
        }
        if ($line -match 'Shadow V11 archive fallback code=(-?\d+)') { $fall=$Matches[1]; continue }
        if ($line -match 'Shadow V11 enabled fair=(true|false) monitor=(true|false) adapt=(true|false) stream=(true|false)') {
            $fair = $Matches[1]; $watch = $Matches[2]; $adapt = $Matches[3]; $flow = $Matches[4]; continue
        }
        if ($line -match 'frame generation by (FSR|MVFG|DLSS|Skodar|DittoSR) at the start, \d+ generated to each frame \(([2-6]x)') {
            $requested = "$($Matches[1]) $($Matches[2])"; continue
        }
        if ($line -match 'DLSS Frame Generation switched on=true times=([2-6]) .*code=0 result="ok"') { $seen="DLSS $($Matches[1])x"; continue }
        if ($line -match 'DLSS Frame Generation switched on=false .*code=0 result="ok"') { $seen='off'; continue }
        if ($line -match 'frame generation off at the start') { $requested='off'; continue }
        if ($line -match '(FSR|MVFG|DLSS|Skodar|DittoSR) frame generation: on, \d+ generated to each frame of the title \(([2-6]x)') {
            $seen = "$($Matches[1]) $($Matches[2])"; continue
        }
        if ($line.Contains('Shadow V11 main cap applied')) { $cap = 'appliquée de 15 à 2'; continue }
        if ($line.Contains('Shadow V11 could not apply')) { $cap = 'échec'; continue }
        if ($line -match 'title-main identified priority=(-?\d+)') { $prio = $Matches[1]; continue }
        if ($line -match 'DLSS: feature made render=(\d+x\d+) output=(\d+x\d+)') {
            $dlss = "$($Matches[1]) vers $($Matches[2])"
            $perf='?'
            if ($line -match 'perf_quality=(\d+)') { $perf=$Matches[1] }
            continue
        }
        if ($line -match 'output size this run: (\d+x\d+)') { $size = $Matches[1]; continue }
        $time = '-'
        if ($line -match '^\s*(\d{4}-\d{2}-\d{2}T\d\d:\d\d:\d\d(?:\.\d+)?Z)') {
            $dt = [DateTime]::MinValue
            if ([DateTime]::TryParse($Matches[1],$inv,$style,[ref]$dt)) {
                if ($tz) { $dt = [TimeZoneInfo]::ConvertTimeFromUtc($dt,$tz) }
                $time = $dt.ToString('HH:mm:ss.fff',$inv)
            }
        }
        if ($line -match 'a draw or dispatch waited for its pipeline in play ms=(\d+).*?was_disk_only=(true|false).*?\bpso=([0-9a-f]{32})\b') {
            $slowPso.Add("$time $($Matches[1]) $($Matches[2]) $($Matches[3])")
            continue
        }
        if ($line -match 'host: (\d+\.\d+) fps, (\d+\.\d+) ms/frame \((\d+\.\d+) ms preparing: .*? MB; (\d+\.\d+) ms on the GPU; .*?\), (\d+) draws/frame;') {
            $gpuRows.Add("$time $($Matches[1]) $($Matches[2]) $($Matches[3]) $($Matches[4]) $($Matches[5])")
            if ([double]::Parse($Matches[4], $inv) -ge 50) { $gpuLong++ }
            continue
        }
        if ($line -match 'by what ran \(LARP_CARD_TIMES\), per frame over (\d+) frames: graphics queue ([0-9.]+) ms in \d+ kinds, compute queue ([0-9.]+) ms in \d+ kinds, ([0-9.]+) marks not taken') {
            $gpuZones.Add("$time $($Matches[1]) $($Matches[2]) $($Matches[3]) $($Matches[4])")
            # Limiter le bilan aux identifiants de shader et aux valeurs numériques.
            $count=0
            foreach($m in [regex]::Matches($line,'[:;] (compute|draws: (?:mesh|vertex)) ([a-f0-9]{16})(?: \+ (?:pixel )?([a-f0-9]{16}))?(?: \(compute queue\))? (\d+\.\d+) \(([0-9.]+), ([0-9.]+)\)')) {
                $category=if ($m.Groups[1].Value -eq 'compute') { 'calcul' } else { 'dessin' }
                $pixel=if ($m.Groups[3].Success) { $m.Groups[3].Value } else { '-' }
                $leaders.Add("$time $category $($m.Groups[2].Value) $pixel $($m.Groups[4].Value) $($m.Groups[6].Value)")
                $count++
                if ($count -ge 5) { break }
            }
            foreach ($m in [regex]::Matches($line,'[:;] compute (0a5ecfee6b79e13b|bc76c37f9fa3672b|12b0005a30bc18a9|191ecaed66eea3b1)( \(compute queue\))? (\d+\.\d+) \(([0-9.]+), ([0-9.]+)\)')) {
                $which=if ($m.Groups[2].Success) { 'calcul' } else { 'graphique' }
                $shadows112.Add("$time $($m.Groups[1].Value) $which $($m.Groups[3].Value) $($m.Groups[4].Value) $($m.Groups[5].Value)")
            }
            if ($line -match '[:;] compute 0a5ecfee6b79e13b(?: \(compute queue\))? (\d+\.\d+) \(([0-9.]+), ([0-9.]+)\)') {
                $hairGpu.Add("$time $($Matches[1]) $($Matches[2]) $($Matches[3])")
                $hairMax = [Math]::Max($hairMax,[double]::Parse($Matches[1],$inv))
            }
            continue
        }
        if ($line -match 'times between presents over (\d+) frames.*?median ([0-9.]+), 95th percentile ([0-9.]+), 99th ([0-9.]+), longest ([0-9.]+);') {
            $frames.Add("$time $($Matches[1]) $($Matches[2]) $($Matches[3]) $($Matches[4]) $($Matches[5])")
            continue
        }
        if (!$line.Contains('v11beat ')) { continue }
        if ($line -notmatch '\bv11beat ((?:\d{1,15} ){3}(?:(?:-1|\d{1,3}) ){2}(?:\d{1,15} ){41}\d{1,15})\s*$') {
            $invalid++; continue
        }
        $sample = $Matches[1]
        [long[]]$v = $sample.Split(' ')
        $rows.Add("$time $sample")
        if ($v[27] -gt 0 -and $v[28] -eq 0) { $loadWindows++ }
        if ($v[26] -gt 0 -and ($v[27]+$v[28]+$v[29]+$v[30]) -eq 0 -and $v[1] -gt 0 -and $v[1] -le 1500 -and $v[8]*1000 -lt $v[1]*10) { $slowFrames++ }
        $anyGen += $v[18]
        if ($v[0] -lt 180000) {
            $earlyN++
            if ($v[32] -gt $earlyQ) { $earlyQ = $v[32] }
            $earlyReads += $v[35]; $earlyMain += $v[45]; $earlyErrors += $v[44]
            continue
        }
        if ($v[32] -gt 250000) {
            $bigQ++
            if ($v[27] -gt 0 -and $v[28] -eq 0) { $waitingQ++ }
        }
        $usable++
        $msTotal += $v[1]
        $baseFrames += $v[8]
        $dxFrames += $v[23]
        $generated += $v[18]
        if ($v[3] -ge 0) { $cpuValid++ }
        if ($v[3] -ge 95) { $cpu95++ }
        if ($v[17] -eq 1) { $eco++ }
        # Distinguish a missing sample from a measured lack of change.
        $viewStill = $v[19] -ge 5 -and $v[20] -eq 0
        $isQuiet = $v[21] -ge 50 -and $v[21] -eq $v[22]
        if ($v[19] -ge 5) { $cam++ }
        if ($viewStill) { $still++ }
        if ($v[21] -ge 50) { $pcm++ }
        if ($isQuiet) { $mute++ }
        # 26-30 are tick counters. One menu tick makes the whole window
        # unsuitable for attributing an involuntary streaming pause.
        $state = 'inconnu'
        $observations = $v[26]+$v[27]+$v[28]+$v[29]+$v[30]
        if ($observations -gt 0) { $covered++ }
        if ($v[28] -gt 0) {
            $ui++; $state='menu'
        } elseif ($v[27] -gt 0) {
            $world++; $state='chargement'
            if ($v[32] -ge 1000000) { $worldBig++ }
        } elseif ($v[29] -gt 0) {
            $other++; $state='autre_pause'
        } elseif ($v[30] -gt 0 -or $observations -eq 0) {
            $unsure++
        } else {
            $live++; $state='jeu'
            if ($v[20] -ge 5 -and $v[21] -gt 0) {
                $cameraTime += $v[1]; $cameraBase += $v[8]; $cameraDx += $v[23]
            }
        }
        if ($state -eq 'jeu' -and $v[1] -gt 0 -and $v[1] -le 1500) {
            $playTime += $v[1]
            $playFrames += $v[8]
            $playN++
            if ($v[9] -ge 100) { $gap100++ }
            if ($v[9] -ge 200) { $gap200++ }
            if ($v[9] -gt $gapPeak) { $gapPeak=$v[9] }
            if ($v[32] -ge 100000) { $queueSlow++ }
            if ($v[32] -gt $queuePeak) { $queuePeak=$v[32] }
            if ($v[3] -ge 0) { $playCpu++ }
            if ($v[3] -ge 95) { $playHigh++ }
        }
        if ($state -eq 'jeu' -and $v[1] -gt 0 -and $v[1] -le 1500 -and $v[8] * 1000 -lt 10 * $v[1]) {
            $slowPlay++
            $slowPlayRun += $v[1]
            if ($slowPlayRun -gt $maxSlowRun) { $maxSlowRun=$slowPlayRun; $worstEnd=$time }
        } else { $slowPlayRun=0L }
        if ($state -eq 'chargement') {
            if (!$current) { $worldRuns++ }
            $current += $v[1]
            if ($current -gt $longest) { $longest = $current }
        } else { $current=0L }
        if ($viewStill -and $isQuiet) {
            $both++
            if ($state -eq 'chargement') { $bothWorld++ }
            elseif ($state -eq 'menu') { $bothUI++ }
            elseif ($state -eq 'jeu') { $bothLive++ }
            else { $bothOther++ }
        }
        for ($c=31; $c -le 46; $c++) {
            $sumIO[$c]+=$v[$c]
            if ($v[$c] -gt $peakIO[$c]) { $peakIO[$c]=$v[$c] }
        }
        if (($state -eq 'chargement' -or ($viewStill -and $isQuiet) -or $v[34] -ge 250000) -and $summaryIO.Count -lt 100) {
            $summaryIO.Add("$time $state $($v[27]) $($v[28]) $($v[31]) $($v[43]) $($v[32]) $($v[34]) $($v[37]) $($v[38]) $($v[39]) $($v[40]) $($v[41]) $($v[42]) $($v[44])")
        }
        if (($viewStill -or $isQuiet) -and $events.Count -lt 35) {
            $events.Add("$time $state  caméra fixe $viewStill | PCM nul $isQuiet | CPU $($v[3]) % | images de base $($v[8]) | interpolées $($v[18])")
        }
        $warn = @()
        if ($v[2] -gt $late) { $late = $v[2] }
        if ($v[2] -ge 500) { $longWake++; $warn += "observateur $($v[2])" }
        for ($i=0; $i -lt 5; $i++) {
            $j = if ($i -eq 4) { 23 } else { 5+3*$i }
            $ms = [Math]::Max($v[$j+1],$v[$j+2])
            if ($v[$j] -gt 0) { $active[$i]++ }
            if ($ms -gt $maxima[$i]) { $maxima[$i] = $ms }
            if ($ms -ge 500) {
                $above[$i]++
                # Pacing calls can stop by design while spatial output remains active.
                if ($i -ne 2) { $warn += "$($names[$i]) $ms" }
            }
        }
        if ($warn.Count) {
            $slow++
            if ($flags.Count -lt 30) { $flags.Add("$time  " + ($warn -join ' | ')) }
        }
    }
    $summary = @(
        "LARP 0.6.3 | V11.3 | $Mode | heures de fin des relevés en heure de $zone",
        "Mode optimisé détecté $fair | suivi détecté $watch | adaptation $adapt | chargement V11 $flow | priorité initiale $prio | limite $cap",
        "Sortie $size | DLSS $dlss | relevés V11 $($rows.Count) | lignes V11 incomplètes $invalid"
    )
    if (!$disk) { $disk = 'non relevé' }
    $summary += @(
        "Profil imposé au lancement | mode $scale | détail textures $textures | netteté $sharp | flou $blur",
        "Pipelines au démarrage | traités $made | créés sans binaire en cache $newPso | dernière attente cumulée mesurée $pso ms",
        "Prélecture des archives au démarrage | $warm | blocs du dernier enregistrement $learned",
        "Volumes selon Windows | $disk| code du premier refus de réouverture $fall",
        "Avant 180 s du suivi | relevés $earlyN | file max $earlyQ µs | lectures $earlyReads | via des accès auxiliaires $($earlyReads-$earlyMain) | erreurs $earlyErrors",
        'Le signe ? indique une mesure absente. La durée en file concerne une tâche et ne mesure pas la durée du freeze.'
    )
    if ($ioWindows) {
        $summary += "Session entière dès le début du suivi | attente du monde estimée $(($ioTotal/1e6).ToString('0.00',$inv)) s | maximum $(($ioPeak/1e6).ToString('0.00',$inv)) s | fenêtres avec attente hors menu $loadWindows"
        $summary += "Session entière | relevés de jeu seul sous 10 images de base par seconde $slowFrames | intervalles de plus de 1,5 s exclus"
    }
    $summary += "Mode $wantType demandé | code DLSS relevé $perf | travailleurs $threads | regroupement $batch | accès auxiliaires plafonnés à $extra sur volume inconnu"
    $summary += "Image au premier réglage | reflets $refl | calcul volumétrique déplafonné $vol | filtre de luminance HDR actif $grain"
    $summary += "Ombres au démarrage | écran $screen | douces $soft | soleil RT $sun | cheveux $tiles"
    $wantedTiles = if ($HairTiles -eq 1) { 'LARP' } else { 'jeu' }
    if ($screen -ne '0' -or $soft -ne 'low' -or $tiles -ne $wantedTiles) { $summary += 'Réglages des ombres à vérifier dans le journal.' }
    $summary += "Pipeline ciblé b34cfff9 | état $resident | pendant le préchargement $startup | attentes de pipelines détaillées $($slowPso.Count)"
    if ($extraRows.Count) {
        $summary += "Lectures anticipées sur la session | blocs lus $advanced | utilisés au moins une fois $used | échecs ou repli $canceled"
    } else { $summary += 'Mesures de lecture anticipée absentes.' }
    if ($hairGpu.Count) {
        $summary += "Masque des cheveux | chronométré dans $($hairGpu.Count) relevés sur $($gpuZones.Count) | maximum des moyennes $($hairMax.ToString('0.00',$inv)) ms par image"
    } elseif ($gpuZones.Count) { $summary += 'Masque des cheveux absent des opérations listées. Son coût reste inconnu.' }
    if ($grain -ne 'true') { $summary += 'Filtre HDR non confirmé. La netteté doit être active sur la sortie DLSS HDR.' }
    if (($refl -ne 'medium' -or $vol -ne 'off')) { $summary += 'Vérifier les reflets et les effets volumétriques dans le journal.' }
    if ($playTime -gt 0) {
        $playAvg = ($playFrames * 1000.0 / $playTime).ToString('0.00',$inv)
        $summary += "Jeu actif après 3 min | moteur $playAvg i/s de base | CPU total à 95 % ou plus dans $playHigh / $playCpu relevés"
    }
    if ($playN -gt 0) {
        $summary += "Jeu actif | relevés avec écart entre images de base >=100 ms $gap100 / $playN | dont >=200 ms $gap200 | écart maximal $gapPeak ms"
        $summary += "Jeu actif | relevés avec attente en file >=100 ms $queueSlow / $playN | attente maximale $([Math]::Round($queuePeak/1000.0)) ms"
        $summary += 'Chaque relevé compte une fois, même si plusieurs écarts surviennent. Une lecture en attente ne mesure pas la durée du gel visuel.'
    }
    if ($world -gt 0) {
        $summary += "Sur $world relevés avec attente du monde sans menu, $worldBig signalent aussi une tâche en file depuis au moins une seconde."
    }
    $summary += "Jeu après 3 min | relevés sous 10 i/s de base $slowPlay sur $playN | série la plus longue $maxSlowRun ms, fin $worstEnd"
    $summary += "Session entière | fenêtres du moteur avec attente GPU moyenne de 50 ms ou plus $gpuLong sur $($gpuRows.Count) | mesures détaillées $($gpuZones.Count)"
    $summary += 'Les mesures en jeu actif écartent les menus, les pauses, les états inconnus et les fenêtres de suivi de plus de 1,5 s.'
    $summary += 'Les attentes du moteur ne mesurent pas la durée de chaque effet. Les files graphiques et de calcul peuvent travailler en parallèle.'
    $jobs = if ($slIntervals) { $sl[7] } else { '?' }
    $summary += "Renfort de lecture activé $reserve | renforts adaptatifs $elastic | tâches prises en charge sur la session $jobs"
    $expectedBatch = 'true'
    if ($batch -ne $expectedBatch) {
        $summary += 'Activation des lectures groupées non confirmée. Vérifie le profil et env.ini.'
    }
    if ($countIO) {
        $pauseS = ($add[8]/1e6).ToString('0.00',$inv)
        $maxS = ($peakPause/1e6).ToString('0.00',$inv)
        $summary += @(
            "Après 180 s | relevés détaillés $countIO / $usable | temps en attente du monde estimé $pauseS s | attente la plus longue $maxS s | passages du seuil de 1 s $($add[10])",
            "Lectures groupées réussies $($add[1]) | demandes servies en réutilisant ces blocs $($add[2]) | retours à la lecture individuelle $($add[3])",
            "Temps cumulés des travailleurs en ms | lecture $([long]($add[4]/1000)) | zlib $([long]($add[5]/1000)) | réutilisation et attente des blocs $([long]($add[7]/1000)) | tâches complètes $([long]($add[6]/1000))",
            "Les tâches se chevauchent. Le temps de chaque étape est inclus dans la durée des tâches complètes.",
            "La durée de pause repose sur les états successifs du jeu hors menu. Les intervalles entre deux mesures supérieurs à 500 ms sont écartés. La plus longue pause peut avoir commencé avant 180 s."
        )
    } else { $summary += 'Détail des lectures et des durées absent après 180 s.' }
    $matchScale=$scale -eq $wantMode -or ($RenderScale -eq 770 -and $scale -eq 'ultra quality') -or
        ($RenderScale -eq 667 -and $scale -eq 'quality') -or ($RenderScale -eq 1000 -and $scale -in 'native','1.0')
    $matchSharp=$sharp -eq $WantedSharp -or ($WantedSharp -eq 'off' -and $sharp -in '0','0.0')
    $validMode=if ($RenderScale -eq 875) { $dlss -match $wantSize -and $perf -eq $wantQuality } else { $dlss.EndsWith(" vers $WantedOutput") }
    if ($size -ne $WantedOutput -or $textures -notin 'full','0' -or !$matchScale -or !$validMode -or
        $blur -notin '0','off' -or !$matchSharp) {
        $summary += 'Réglages demandés non confirmés. Vérifie les valeurs de rendu et la ligne DLSS.'
        Write-Warning $summary[-1]
    }
    if ($watch -ne 'true'  -or !$rows.Count) {
        $summary += "Suivi non confirmé. Vérifier env.ini, LARP_LOG et la compilation. Une mesure absente ne signifie pas zéro blocage."
        Write-Warning $summary[-1]
    }
    if ($withFg) {
        $summary += "Génération souhaitée $expected | au démarrage $requested | dernière activation $seen | MFG Unlocker $mfg"
        $summary += "Streamline sur la session | relevés $slIntervals | simples $($sl[1]) | doubles $($sl[2]) | supérieures à deux $($sl[3]) | nulles $($sl[4]) | invalides $($sl[5]) dont alertes mémoire $($sl[6])"
        $summary += 'Seuls les retours Streamline sans erreur et avec un état normal comptent. Les appels DXGI de LARP excluent les présentations supplémentaires effectuées par le pilote. La réception côté écran reste inconnue.'
        $confirmed = if ($Mode -eq 'triple') { $triple -gt 0 -and $sl[3] -ge $triple } else { $sl[2] -gt 0 }
        if ($Mode -eq 'triple') {
            if ($extraRows.Count) {
                $summary += "Retours de trois présentations sur la session $triple | après 3 min $threeLate"
            } else { $summary += 'Compte exact des retours triples indisponible.' }
            if ($confirmed) { $summary += 'DLSS-G x3 observé par Streamline. Des retours triples ponctuels ne garantissent pas une cadence régulière.' }
            else { $summary += 'DLSS-G x3 non confirmé. Revenir au raccourci Fluide x2.' }
        } elseif ($confirmed) {
            $summary += "DLSS-G x2 observé par Streamline | présentations doubles après 3 min $slLate"
        } else {
            $summary += 'DLSS-G x2 non observé par Streamline. Une option cochée ne suffit pas.'
        }
    } else {
        $summary += "Génération souhaitée $expected | au démarrage $requested | dernière activation $seen | interpolations acceptées sur la session $anyGen"
    }
    Write-Host $summary[-1]
    $wantedFlow = 'true'
    if ($flow -ne $wantedFlow) {
        $summary += 'Activation du mode de chargement inattendue. Vérifier env.ini et la compilation.'
        Write-Warning $summary[-1]
    }
    if ($fair -ne 'true' -or $adapt -ne 'true') {
        $summary += 'Mode V11 complet non confirmé. Vérifier env.ini et la compilation.'
        Write-Warning $summary[-1]
    }
    if (($requested -ne '?' -and $requested -ne $expected) -or ($seen -ne '?' -and $seen -ne $expected) -or
        ($expected -eq 'off' -and ($anyGen -gt 0 -or $sl[2] -gt 0 -or $sl[3] -gt 0)) -or
        ($withFg -and (!$confirmed -or $mfg -eq 'échec'))) {
        $summary += 'Génération demandée non confirmée. Vérifier env.ini, les DLL du dossier bin et le journal.'
        Write-Warning $summary[-1]
    }
    if ([IO.File]::Exists([IO.Path]::ChangeExtension($Path,'clock'))) {
        $clock = [IO.Path]::ChangeExtension($Path,'clock')
        $clockStart = $clockEnd = '?'
        $gaps = New-Object 'System.Collections.Generic.List[string]'
        if (Test-Path -LiteralPath $clock -PathType Leaf) {
            foreach ($s in [IO.File]::ReadLines($clock)) {
                if ($s -match '^start (Paris|UTC) ([0-9:.]+)$') { $clockStart = "$($Matches[2]) $($Matches[1])" }
                elseif ($s -match '^end ([0-9:.]+) (\d+) (\d+)$') { $clockEnd = "$($Matches[1]) | actualisations $($Matches[2]) | intervalle max $($Matches[3]) ms" }
                elseif ($s -match '^gap ([0-9:.]+) (\d+)$') { $gaps.Add("$($Matches[1])  $($Matches[2]) ms") }
            }
        }
        $summary += @('',"Horloge Windows | début $clockStart | fin $clockEnd",
            "Intervalles de 500 ms ou plus entre mises à jour de la fenêtre, toutes phases incluses | $($gaps.Count)")
        if ($clockEnd -eq '?') { $summary += 'Horloge absente ou relevé incomplet. Ne rien conclure de son absence.' }
        $summary += $gaps.ToArray()
    }
    if (!$usable -or !$msTotal) { $summary += "Aucun relevé exploitable au-delà de trois minutes." }
    else {
        $moving = 'indisponible'
        if ($cameraTime -gt 0) {
            $mbase = ($cameraBase*1000.0/$cameraTime).ToString('0.00',$inv)
            $mdx = ($cameraDx*1000.0/$cameraTime).ToString('0.00',$inv)
            $moving = "moteur $mbase i/s | DXGI $mdx i/s"
        }
        $summary += @(
            '',
            "Lecture des pauses après trois minutes | échantillons avec état $covered / $usable",
            "Relevés par catégorie | menu ou carte $ui | attente du monde sans menu $world | autre pause $other | indéterminé $unsure | jeu $live",
            "Caméra fixe et PCM nul | menu $bothUI | attente du monde $bothWorld | jeu $bothLive | autre ou indéterminé $bothOther",
            "Séries de relevés avec attente du monde hors menu $worldRuns | durée des fenêtres de la plus longue série $longest ms",
            "Caméra mobile sans pause détectée | $moving",
            "Tâches DirectStorage terminées $($sumIO[31]) | erreurs $($sumIO[44]) | demandes de priorité normale supplémentaires $($sumIO[39])",
            "Maxima en microsecondes | file $($peakIO[32]) | traitement $($peakIO[33]) | réception du statut $($peakIO[34]) | lecture $($peakIO[37]) | décompression zlib $($peakIO[38])",
            "Attente en file supérieure à 250 ms | $bigQ relevés sur $usable | dont $waitingQ avec monde en attente hors menu sur $world",
            "Lectures via un accès auxiliaire $($sumIO[35]-$sumIO[45])",
            "Lectures fichier $($sumIO[35]) dont via handle principal $($sumIO[45]) | octets $($sumIO[36]) | profondeur max $($peakIO[43]) | reports pour zone temporaire $($sumIO[46])",
            "Refus liés au budget $($sumIO[40]) | refus liés à une allocation $($sumIO[41]) | images de base sans interpolation pendant une attente $($sumIO[42])",
            "Les relevés durent environ une seconde. Un seul passage dans un menu classe tout le relevé en menu. Les durées incluent les bords de chaque fenêtre.",
            "La file et les statuts sont chronométrés à la fin de chaque étape. Un zéro sans activité peut signifier une mesure absente."
        )
        if ($summaryIO.Count) {
            $summary += @('', 'Détail des premières fenêtres signalées, 100 au maximum',
                'heure état attente_ticks menu_ticks tâches profondeur file_us statut_us lecture_us zlib_us promues refus_budget refus_place images_sans_FG erreurs') + $summaryIO.ToArray()
        }
        $baseRate = ($baseFrames*1000.0/$msTotal).ToString('0.00',$inv)
        $dxRate = ($dxFrames*1000.0/$msTotal).ToString('0.00',$inv)
        $genRate = ($generated*1000.0/$msTotal).ToString('0.00',$inv)
        $prefix = "Interpolées après 3 min $generated"
        $avg = "Moyennes après 3 min | moteur $baseRate i/s | présentations DXGI acceptées $dxRate i/s | dont interpolées $genRate i/s"
        if ($withFg) {
            $prefix = if ($Mode -eq 'triple') { "Retours triples valides après 3 min $threeLate" } else { "Retours doubles valides après 3 min $slLate" }
            $avg = "Moyennes après 3 min | moteur $baseRate i/s | appels DXGI de LARP acceptés $dxRate i/s"
        }
        $summary += @(
            '',
            $avg,
            "$prefix | passages CPU >=95 % $cpu95 / $cpuValid | attentes courtes activées $eco / $usable",
            "Caméra fixe $still / $cam relevés comparables | PCM entièrement nul $mute / $pcm relevés mesurables | les deux $both",
            "Un dénominateur nul indique une mesure indisponible. Caméra fixe et silence peuvent être normaux dans les menus.",
            "Après les 3 premières minutes du moteur, $usable relevés dont $slow avec au moins un signal de 500 ms ou plus.",
            "Retard maximal du suivi $late ms | nombre de retards de 500 ms ou plus, $longWake."
        )
        for ($i=0; $i -lt 5; $i++) {
            if (!$active[$i] -and !$maxima[$i]) { $summary += "$($names[$i]) | aucune activité mesurée, résultat indéterminé" }
            else { $summary += "$($names[$i]) | activité sur $($active[$i]) relevés | écart ou ancienneté max $($maxima[$i]) ms | >= 500 ms sur $($above[$i]) relevés" }
        }
    }
    $summary += @(
        '',
        "Un arrêt peut couvrir plusieurs relevés. Menus, pause, chargement et fermeture peuvent aussi arrêter une activité.",
        "Chaque activité donne un nombre, un écart maximal entre événements terminés et le temps depuis le dernier événement, en ms.",
        "Trois zéros avant le premier événement ne confirment aucune activité. Le CPU est estimé, -1 signifie indisponible.",
        "Les présentations Windows réussies ne garantissent pas la réception sur le PC local. La cadence audio seule ne déclenche pas une alerte."
    )
    if ($events.Count) {
        $summary += @('',"Premiers indices de caméra fixe ou PCM nul, 35 au maximum. Une valeur False peut correspondre à une voie absente.") + $events.ToArray()
    }
    if ($flags.Count) {
        $summary += @('',"Premiers relevés signalés après 3 min, 30 au maximum. Durées en ms.") + $flags.ToArray()
    }
    $summary += @(
        '',
        'Suivi par seconde, session complète',
        'heure depuis_debut_ms fenetre_ms retard_ms CPU_total_pct CPU_LARP_pct jeu_n jeu_ecart jeu_age image_n image_ecart image_age cadence_n cadence_ecart cadence_age spatial_n spatial_ecart spatial_age attente_reduite generees_OK vues comparees_differentes pcm pcm_nul dxgi_n dxgi_ecart dxgi_age jeu_actif attente_monde menu autre_pause incertain taches file_us traitement_us statut_us lectures octets lecture_us zlib_us promues refus_budget refus_place sans_FG profondeur erreurs handle_principal reports'
    ) + $rows.ToArray()
    $summary += @('','Présentations du moteur par intervalle, session complète','heure images mediane_ms p95_ms p99_ms maximum_ms') + $frames.ToArray()
    if ($extraRows.Count) {
        $summary += @('','Lectures anticipées et retours triples','depuis_debut_ms triples lectures_avance echecs premieres_utilisations') + $extraRows.ToArray()
    }
    if ($slowPso.Count) {
        $summary += @('','Attentes détaillées de pipelines en jeu','heure_fin attente_ms uniquement_sur_disque identifiant') + $slowPso.ToArray()
    }
    if ($hairGpu.Count) {
        $summary += @('','Masque des ombres des cheveux, fenêtres avec mesure disponible','heure_fin moyenne_ms_par_image passages_par_image plus_long_ms') + $hairGpu.ToArray()
    }
    if ($shadows112.Count) {
        $summary += @('','Calculs des ombres mesurés, par file. Un identifiant absent ne vaut pas zéro.',
            'Cheveux 0a5ecfee6b79e13b | général bc76c37f9fa3672b | rayons 12b0005a30bc18a9 | cascades 191ecaed66eea3b1',
            'heure_fin shader file moyenne_ms_par_image passages_par_image plus_long_ms') + $shadows112.ToArray()
    }
    if ($leaders.Count) {
        $summary += @('','Opérations GPU parmi les plus longues, au plus cinq reconnues par relevé','heure_fin type shader pixel moyenne_ms_par_image plus_long_ms') + $leaders.ToArray()
    }
    if ($gpuRows.Count) {
        $summary += @('','Fenêtres du moteur, session entière', 'heure_fin base_ips image_ms préparation_ms attente_gpu_ms dessins') + $gpuRows.ToArray()
    }
    if ($gpuZones.Count) {
        $summary += @('','Chronométrage du GPU par file, session entière', 'heure_fin images file_graphique_ms file_calcul_ms marques_omises_par_image') + $gpuZones.ToArray()
    }
    if ($slRows.Count) {
        $summary += @('','États Streamline et renfort de lecture par intervalle','depuis_debut_ms simples doubles plus_de_deux nulles invalides dont_alertes_memoire taches_renfort') + $slRows.ToArray()
    }
    $summary += @('','Détail V11 par intervalle, session complète','depuis_debut_ms groupes reutilisations replis lecture_us zlib_us taches_us reutilisation_us monde_us plus_longue_us seuil_1s') + $details.ToArray()
    [IO.File]::WriteAllLines($Report,[string[]]$summary,[Text.Encoding]::UTF8)
    Write-Host $summary[1]
    Write-Host $summary[2]
}
