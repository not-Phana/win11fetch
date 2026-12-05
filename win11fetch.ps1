<#
.SYNOPSIS
    win11fetch - Real-time Windows 11 fastfetch-style system monitor CLI.

.DESCRIPTION
    Displays a Fluent Windows 11 ASCII logo alongside real-time updating system
    telemetry (OS, Kernel, Uptime, Clock, Shell, Display, Terminal, CPU, GPU,
    Memory, Disks, Local IP, Locale) in PowerShell and Command Prompt.

.PARAMETER Once
    Print a single snapshot and exit immediately.

.PARAMETER CallerShell
    Override the detected shell string (used by cmd.exe wrapper).

.PARAMETER Version
    Show the win11fetch version and exit.

.PARAMETER Help
    Show usage information and exit.
#>
[CmdletBinding()]
param(
    [switch]$Once,
    [string]$CallerShell = '',
    [switch]$Version,
    [Alias('h')]
    [switch]$Help
)

$Win11FetchVersion = '1.0.0'

if ($Version) {
    Write-Output "win11fetch v$Win11FetchVersion"
    return
}

if ($Help) {
    Write-Output @"
win11fetch v$Win11FetchVersion - Real-time Windows 11 system info CLI

USAGE:
    win11fetch              Run in real-time live monitor mode (Q / Esc / Enter / Ctrl+C to exit)
    win11fetch -Once        Print a single snapshot and exit
    win11fetch -Version     Show version
    win11fetch -Help        Show this help message
"@
    return
}

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$esc = [char]27
$rst = "$esc[0m"
$bold = "$esc[1m"
$dim = "$esc[38;2;120;140;165m"
$cKey = "$esc[38;2;0;188;242m"
$cVal = "$esc[38;2;235;245;255m"
$cSep = "$esc[38;2;90;115;140m"
$clrEol = "$esc[K"

# Fluent Windows 11 4-pane palette
$cTL = "$esc[38;2;0;188;242m"
$cTR = "$esc[38;2;0;152;235m"
$cBL = "$esc[38;2;0;120;212m"
$cBR = "$esc[38;2;0;90;180m"

try { Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction SilentlyContinue } catch {}

# Gather static / initial Windows telemetry
$osCaption = 'Windows 11'
$osBuild = 'Unknown'
$osArch = $env:PROCESSOR_ARCHITECTURE
$osVersion = [System.Environment]::OSVersion.Version.ToString()
$bootTime = (Get-Date)

try {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    if ($os) {
        $osCaption = ($os.Caption -replace 'Microsoft ', '').Trim()
        $osBuild = $os.BuildNumber
        $osArch = if ($os.OSArchitecture -match '64') { 'x86_64' } else { $os.OSArchitecture }
        $osVersion = $os.Version
        if ($os.LastBootUpTime) { $bootTime = $os.LastBootUpTime }
    }
} catch {}

$hostModel = ''
try {
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    if ($cs) {
        $rawHost = "$($cs.Manufacturer) $($cs.Model)".Trim()
        if ($rawHost -and $rawHost -notmatch 'Default string|To be filled|System Product|System manufacturer') {
            $hostModel = $rawHost
        }
    }
} catch {}

$cpuBaseInfo = 'Unknown'
$cpuLoadInit = $null
try {
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cpu -and $cpu.Name) {
        $threads = if ($cpu.NumberOfLogicalProcessors) { " ($($cpu.NumberOfLogicalProcessors))" } else { '' }
        $ghz = if ($cpu.MaxClockSpeed) { " @ {0:N2} GHz" -f ($cpu.MaxClockSpeed / 1000) } else { '' }
        $cleanCpu = ($cpu.Name -replace '\s*@\s*[\d\.]+\s*GHz', '' -replace '\s+', ' ').Trim()
        $cpuBaseInfo = "$cleanCpu$threads$ghz"
        if ($null -ne $cpu.LoadPercentage) {
            $cpuLoadInit = [int]$cpu.LoadPercentage
        }
    }
} catch {}

$gpuInfo = 'Unknown'
$displayInfo = ''
try {
    $gpus = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue
    $bestGpu = $gpus | Where-Object { $_.Name -notmatch 'Microsoft Basic|Remote|Virtual' } | Select-Object -First 1
    if (-not $bestGpu) { $bestGpu = $gpus | Select-Object -First 1 }
    if ($bestGpu -and $bestGpu.Name) {
        $gpuInfo = ($bestGpu.Name -replace '\s+', ' ').Trim()
    }
    $disp = $gpus | Where-Object { $_.CurrentHorizontalResolution -gt 0 } | Select-Object -First 1
    if ($disp) {
        $hz = if ($disp.CurrentRefreshRate) { ", $($disp.CurrentRefreshRate) Hz" } else { '' }
        $displayInfo = "$($disp.CurrentHorizontalResolution)x$($disp.CurrentVerticalResolution)$hz"
    }
} catch {}

$localIp = ''
try {
    $ipObj = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notmatch '^(127\.|169\.254\.)' -and $_.PrefixOrigin -ne 'WellKnown' } |
        Select-Object -First 1
    if ($ipObj) {
        $localIp = "$($ipObj.IPAddress)/$($ipObj.PrefixLength)"
    }
} catch {}

$termName = if ($env:WT_SESSION) { 'Windows Terminal' }
            elseif ($env:TERM_PROGRAM) { $env:TERM_PROGRAM }
            else { 'Console Host' }

$shellVer = if ($CallerShell) { $CallerShell } else { "PowerShell $($PSVersionTable.PSVersion.ToString())" }
$localeStr = [System.Globalization.CultureInfo]::CurrentCulture.Name
$userHost = "$($env:USERNAME)@$($env:COMPUTERNAME)"

$makeBar = {
    param([int]$pct, [int]$width = 10)
    $clamped = [math]::Max(0, [math]::Min(100, $pct))
    $filled = [math]::Round(($clamped / 100) * $width)
    $empty = $width - $filled
    $barColor = if ($clamped -ge 85) { "$esc[38;2;255;95;95m" }
                elseif ($clamped -ge 65) { "$esc[38;2;255;200;87m" }
                else { "$esc[38;2;0;220;180m" }
    return "$barColor$('█' * $filled)$dim$('░' * $empty)$rst"
}

$pal1 = (30..37 | ForEach-Object { "$esc[$($_)m███" }) -join ''
$pal2 = (90..97 | ForEach-Object { "$esc[$($_)m███" }) -join ''

# Windows 11 ASCII 4-pane logo
$pane = '################'
$logoWidth = 38
$logo = @()
for ($i = 0; $i -lt 7; $i++) {
    $logo += "  $cTL$pane$rst  $cTR$pane$rst  "
}
$logo += (' ' * $logoWidth)
for ($i = 0; $i -lt 7; $i++) {
    $logo += "  $cBL$pane$rst  $cBR$pane$rst  "
}
$blankLogo = ' ' * $logoWidth

$isLive = (-not $Once) -and (-not [Console]::IsOutputRedirected) -and (-not [Console]::IsInputRedirected)

$liveState = [hashtable]::Synchronized(@{
    CpuPct = $cpuLoadInit
    Active = $true
})

$compInfo = $null
try { $compInfo = New-Object Microsoft.VisualBasic.Devices.ComputerInfo } catch {}

$buildLines = {
    param([bool]$showHint)

    $now = Get-Date
    $up = $now - $bootTime
    $upParts = @()
    if ($up.Days -gt 0) { $upParts += "$($up.Days) day$(if ($up.Days -ne 1) {'s'})" }
    if ($up.Hours -gt 0) { $upParts += "$($up.Hours) hour$(if ($up.Hours -ne 1) {'s'})" }
    $upParts += "$($up.Minutes) min$(if ($up.Minutes -ne 1) {'s'})"
    $upParts += "$($up.Seconds) sec$(if ($up.Seconds -ne 1) {'s'})"
    $uptimeStr = $upParts -join ', '
    $timeStr = $now.ToString('ddd yyyy-MM-dd  hh:mm:ss tt')

    $cpuLine = $cpuBaseInfo
    if ($null -ne $liveState.CpuPct) {
        $cPct = [int]$liveState.CpuPct
        $cBar = & $makeBar $cPct 10
        $cpuLine = "$cpuBaseInfo  $cPct% [$cBar]"
    }

    $ramUsedGiB = 0.0
    $ramTotalGiB = 0.0
    $ramPct = 0
    if ($compInfo) {
        try {
            $totB = [double]$compInfo.TotalPhysicalMemory
            $availB = [double]$compInfo.AvailablePhysicalMemory
            if ($totB -gt 0) {
                $ramTotalGiB = [math]::Round($totB / 1GB, 2)
                $ramUsedGiB = [math]::Round(($totB - $availB) / 1GB, 2)
                $ramPct = [math]::Round((($totB - $availB) / $totB) * 100)
            }
        } catch {}
    }
    if ($ramTotalGiB -eq 0.0) {
        try {
            $osNow = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
            if ($osNow -and $osNow.TotalVisibleMemorySize -gt 0) {
                $ramTotalGiB = [math]::Round($osNow.TotalVisibleMemorySize / 1MB, 2)
                $ramUsedGiB = [math]::Round(($osNow.TotalVisibleMemorySize - $osNow.FreePhysicalMemory) / 1MB, 2)
                $ramPct = [math]::Round((($osNow.TotalVisibleMemorySize - $osNow.FreePhysicalMemory) / $osNow.TotalVisibleMemorySize) * 100)
            }
        } catch {}
    }
    $ramBar = & $makeBar $ramPct 10
    $ramStr = ("{0:N2} GiB / {1:N2} GiB ({2}%) " -f $ramUsedGiB, $ramTotalGiB, $ramPct) + "[$ramBar]"

    $diskRows = @()
    try {
        $drives = [System.IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | Sort-Object Name
        foreach ($d in $drives) {
            if ($d.TotalSize -gt 0) {
                $tot = [math]::Round($d.TotalSize / 1GB, 2)
                $used = [math]::Round(($d.TotalSize - $d.TotalFreeSpace) / 1GB, 2)
                $pct = [math]::Round((($d.TotalSize - $d.TotalFreeSpace) / $d.TotalSize) * 100)
                $fs = if ($d.DriveFormat) { " - $($d.DriveFormat)" } else { '' }
                $labelName = $d.Name.TrimEnd('\')
                $diskRows += [PSCustomObject]@{
                    Label = "Disk ($labelName\)"
                    Value = ("{0:N2} GiB / {1:N2} GiB ({2}%){3}" -f $used, $tot, $pct, $fs)
                }
            }
        }
    } catch {}

    $info = @(
        "$bold$cTL$('WELCOME TO WINDOWS 11')$rst",
        "$bold$cKey$($env:USERNAME)$cSep@$cKey$($env:COMPUTERNAME)$rst",
        "$cSep$('─' * ($userHost.Length + 2))$rst",
        "$bold$cKey$('OS')${rst}: $cVal$osCaption (Build $osBuild) $osArch$rst"
    )
    if ($hostModel) {
        $info += "$bold$cKey$('Host')${rst}: $cVal$hostModel$rst"
    }
    $info += @(
        "$bold$cKey$('Kernel')${rst}: $cVal$('Windows NT ' + $osVersion)$rst",
        "$bold$cKey$('Uptime')${rst}: $cVal$uptimeStr$rst",
        "$bold$cKey$('Time')${rst}: $cVal$timeStr$rst",
        "$bold$cKey$('Shell')${rst}: $cVal$shellVer$rst"
    )
    if ($displayInfo) {
        $info += "$bold$cKey$('Display')${rst}: $cVal$displayInfo$rst"
    }
    $info += @(
        "$bold$cKey$('Terminal')${rst}: $cVal$termName$rst",
        "$bold$cKey$('CPU')${rst}: $cVal$cpuLine$rst",
        "$bold$cKey$('GPU')${rst}: $cVal$gpuInfo$rst",
        "$bold$cKey$('Memory')${rst}: $cVal$ramStr$rst"
    )
    foreach ($dr in $diskRows) {
        $info += "$bold$cKey$($dr.Label)${rst}: $cVal$($dr.Value)$rst"
    }
    if ($localIp) {
        $info += "$bold$cKey$('Local IP')${rst}: $cVal$localIp$rst"
    }
    $info += @(
        "$bold$cKey$('Locale')${rst}: $cVal$localeStr$rst",
        "",
        "$pal1$rst",
        "$pal2$rst"
    )
    if ($showHint) {
        $info += ""
        $info += "$dim$('LIVE // Press [Q], [Enter], or [Ctrl+C] to exit')$rst"
    }

    $totalRows = [math]::Max($logo.Count, $info.Count)
    $logoTopPad = [math]::Floor(($totalRows - $logo.Count) / 2)

    $out = @("")
    for ($r = 0; $r -lt $totalRows; $r++) {
        $li = $r - $logoTopPad
        $left = if ($li -ge 0 -and $li -lt $logo.Count) { $logo[$li] } else { $blankLogo }
        $right = if ($r -lt $info.Count) { $info[$r] } else { '' }
        $out += "$left  $right"
    }
    return $out
}

$printStatic = {
    $lines = & $buildLines $false
    $sb = New-Object System.Text.StringBuilder(4096)
    foreach ($l in $lines) {
        [void]$sb.Append($l).Append("`r`n")
    }
    [Console]::Out.Write($sb.ToString())
}

if (-not $isLive) {
    & $printStatic
    [Console]::Out.WriteLine("")
    return
}

$runspace = $null
$psInstance = $null
$inAltScreen = $false
try {
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.Open()
    $runspace.SessionStateProxy.SetVariable('liveState', $liveState)
    $psInstance = [powershell]::Create()
    $psInstance.Runspace = $runspace
    [void]$psInstance.AddScript({
        while ($liveState.Active) {
            try {
                $c = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Measure-Object -Property LoadPercentage -Average
                if ($c -and $null -ne $c.Average) {
                    $liveState.CpuPct = [int][math]::Round($c.Average)
                }
            } catch {}
            Start-Sleep -Milliseconds 500
        }
    })
    [void]$psInstance.BeginInvoke()

    [Console]::Out.Write("$esc[?1049h$esc[2J$esc[H$esc[?25l")
    $inAltScreen = $true

    while ($true) {
        $lines = & $buildLines $true
        $maxRows = [Console]::WindowHeight
        if ($maxRows -le 0) { $maxRows = $lines.Count }
        $drawCount = [math]::Min($lines.Count, $maxRows)

        $sb = New-Object System.Text.StringBuilder(4096)
        [void]$sb.Append("$esc[?7l")
        for ($row = 0; $row -lt $drawCount; $row++) {
            [void]$sb.Append("$esc[$($row + 1);1H$($lines[$row])$clrEol")
        }
        for ($row = $drawCount; $row -lt $maxRows; $row++) {
            [void]$sb.Append("$esc[$($row + 1);1H$clrEol")
        }
        [void]$sb.Append("$esc[?7h")
        [Console]::Out.Write($sb.ToString())

        $exitNow = $false
        for ($t = 0; $t -lt 10; $t++) {
            try {
                if ([Console]::KeyAvailable) {
                    $k = [Console]::ReadKey($true)
                    if ($k.Key -in @('Q', 'Escape', 'Enter')) {
                        $exitNow = $true
                        break
                    }
                }
            } catch {}
            Start-Sleep -Milliseconds 50
        }
        if ($exitNow) { break }
    }
}
finally {
    $liveState.Active = $false
    if ($psInstance) { try { $psInstance.Dispose() } catch {} }
    if ($runspace) { try { $runspace.Close(); $runspace.Dispose() } catch {} }
    if ($inAltScreen) {
        [Console]::Out.Write("$esc[?7h$esc[?25h$esc[?1049l")
    } else {
        try { [Console]::CursorVisible = $true } catch {}
    }
    & $printStatic
    [Console]::Out.WriteLine("")
}
