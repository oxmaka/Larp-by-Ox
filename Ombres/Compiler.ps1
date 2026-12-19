[CmdletBinding()]
param([string]$DXC='dxc.exe')
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot 'Sortie'
foreach ($size in 1000000,2097152) {
    foreach ($opt in '-O3','-Od') {
        $dst=$root
        if ($opt -eq '-Od') { $dst=Join-Path $dst 'nvidia-od' }
        if ($size -eq 2097152) { $dst=Join-Path $dst 'heap-2097152' }
        [void][IO.Directory]::CreateDirectory($dst)
        $file='191ecaed66eea3b1.compute'
        & $DXC -nologo -T cs_6_6 -E main -HV 2021 $opt -Qstrip_reflect -Qstrip_debug -Gis -DLARP_DISABLE_RT_POSITION_TELEMETRY "-DLARP_VIEW_HEAP_SIZE=${size}u" (Join-Path $PSScriptRoot "$file.hlsl") -Fo (Join-Path $dst "$file.dxil")
        if ($LASTEXITCODE -ne 0) { throw 'Échec de compilation DXIL.' }
    }
}
Write-Output $root
