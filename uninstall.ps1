<#
.SYNOPSIS
    Uninstaller for win11fetch.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path ([Environment]::GetFolderPath('UserProfile')) '.local\bin')
)

$removed = @()
foreach ($file in @('win11fetch.ps1', 'win11fetch.cmd')) {
    $path = Join-Path $InstallDir $file
    if (Test-Path $path) {
        Remove-Item $path -Force
        $removed += $path
    }
}

if ($removed.Count -gt 0) {
    Write-Host "Removed win11fetch files:" -ForegroundColor Yellow
    $removed | ForEach-Object { Write-Host "  - $_" }
} else {
    Write-Host "win11fetch is not installed in '$InstallDir'." -ForegroundColor Cyan
}
