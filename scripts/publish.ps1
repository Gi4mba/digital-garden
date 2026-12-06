#requires -Version 7
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$PublishDir,
    [string]$RepoDir = (Split-Path $PSScriptRoot -Parent)
)

. (Join-Path $PSScriptRoot 'Publish.Validation.ps1')
. (Join-Path $PSScriptRoot 'Publish.Images.ps1')
. (Join-Path $PSScriptRoot 'Publish.Sync.ps1')

if (-not $PublishDir) {
    $configPath = Join-Path $PSScriptRoot 'publish.config.json'
    if (-not (Test-Path $configPath)) {
        Write-Host "Manca publish.config.json (vedi publish.config.example.json) o il parametro -PublishDir."
        exit 1
    }
    $PublishDir = (Get-Content $configPath -Raw | ConvertFrom-Json).publishDir
}

$code = Invoke-Publish -PublishDir $PublishDir -RepoDir $RepoDir -WhatIf:$WhatIfPreference

# Lanciato con doppio clic o da un collegamento la finestra si chiuderebbe subito: tienila aperta.
$parent = (Get-Process -Id $PID).Parent
if ($parent -and $parent.ProcessName -eq 'explorer') {
    Read-Host "Premi Invio per chiudere" | Out-Null
}
exit $code
