# Larp by Ox • V11 • GPL-3.0-or-later
# Only numeric telemetry, fixed messages, codes, system specs. Never include a raw log.
function New-OxDiagnostic([string]$HomeDir,[string]$SessionId,[string]$Variant,[int]$ExitValue,[string]$Phase,[int]$Factor,[int]$Compat) {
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
            'Larp by Ox  •  V11  •  LARP 0.6.3',
            "Session $SessionId | phase $Phase | code $ExitValue",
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
                try { Write-ReportV11 -Path $log -Report (Join-Path $stage 'Bilan.txt') -Mode $Variant }
                catch { $lines+='Bilan détaillé indisponible.' }
            }
            $errorCounts=@{}
            foreach ($raw in [IO.File]::ReadLines($log)) {
                $row=$raw -replace '\x1b\[[0-9;]*m',''
                if ($row -match 'Shadow V11 sl ((?:\d{1,15} ){7}\d{1,15})\s*$') {
                    $parts=$Matches[1].Split(' ')
                    if ($Factor -eq 2) { $fg+=[long]$parts[2] }
                    $more+=[long]$parts[3]
                }
                if ($Factor -eq 3 -and $row -match 'Shadow V11 extra \d{1,15} (\d{1,15})(?: \d{1,15}){3}\s*$') { $fg+=[long]$Matches[1] }
                if ($row -match 'preload done, leaving' -and $row -match '\bblobs_not_written=0\b' -and $row -match '\bpack_flushed=true\b') { $okPreload=$true }
                if ($row -match '\b(ERROR|WARN|failed|HRESULT|device removed)\b') {
                    $key=if ($row -match '\b0x([89a-f0-9]{8})\b') { '0x'+$Matches[1] }
                      elseif ($row -match 'device removed|device hung') { 'DXGI' }
                      elseif ($row -match 'DLSS|Streamline|MFG Unlocker') { 'DLSS' }
                      elseif ($row -match 'pipeline|shader') { 'Pipelines et shaders' }
                      elseif ($row -match 'ds[tT]orage') { 'DirectStorage' } else { 'Autre' }
                    $errorCounts[$key]++
                }
            }
            if ($Factor -eq 3 -and $more -lt $fg) { $fg=0L }
            if ($Variant -eq 'preparer') { $lines+="Préparation du cache confirmée $okPreload" }
            else { $lines+="Retours Streamline du facteur demandé $fg" }
            foreach($key in $errorCounts.Keys) { $lines+="Alertes et erreurs $key = $($errorCounts[$key])" }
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
