<#
.SYNOPSIS
    Installer for win11fetch.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path ([Environment]::GetFolderPath('UserProfile')) '.local\bin'),
    [string]$Repo = 'not-Phana/win11fetch-',
    [string]$Branch = 'main'
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $InstallDir)) {
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
}

$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$localPs1 = Join-Path $scriptRoot 'win11fetch.ps1'
$localCmd = Join-Path $scriptRoot 'win11fetch.cmd'

$targetPs1 = Join-Path $InstallDir 'win11fetch.ps1'
$targetCmd = Join-Path $InstallDir 'win11fetch.cmd'

if ((Test-Path $localPs1) -and (Test-Path $localCmd)) {
    $ps1Content = [System.IO.File]::ReadAllText($localPs1, $utf8NoBom)
    $cmdContent = [System.IO.File]::ReadAllText($localCmd, $utf8NoBom)
} else {
    $baseUrl = "https://raw.githubusercontent.com/$Repo/$Branch"
    Write-Host "Downloading win11fetch from $baseUrl ..." -ForegroundColor Cyan
    $ps1Content = (Invoke-WebRequest -Uri "$baseUrl/win11fetch.ps1" -UseBasicParsing).Content
    $cmdContent = (Invoke-WebRequest -Uri "$baseUrl/win11fetch.cmd" -UseBasicParsing).Content
}

[System.IO.File]::WriteAllText($targetPs1, $ps1Content, $utf8Bom)
[System.IO.File]::WriteAllText($targetCmd, $cmdContent, $utf8NoBom)

# Add InstallDir to User PATH if missing
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
$pathParts = @()
if ($userPath) {
    $pathParts = $userPath -split ';' | Where-Object { $_ -ne '' }
}

$normalizedTarget = $InstallDir.TrimEnd('\')
$alreadyInPath = $pathParts | Where-Object { $_.TrimEnd('\') -ieq $normalizedTarget }

if (-not $alreadyInPath) {
    $newUserPath = (@($pathParts) + $InstallDir) -join ';'
    [Environment]::SetEnvironmentVariable('Path', $newUserPath, 'User')
    Write-Host "Added '$InstallDir' to User PATH." -ForegroundColor Yellow
}

if (($env:Path -split ';' | ForEach-Object { $_.TrimEnd('\') }) -notcontains $normalizedTarget) {
    $env:Path = "$InstallDir;$env:Path"
}

Write-Host "Installed win11fetch to: $InstallDir" -ForegroundColor Green
Write-Host "Run 'win11fetch' (live mode) or 'win11fetch -Once' (snapshot) in PowerShell or cmd!" -ForegroundColor Cyan
