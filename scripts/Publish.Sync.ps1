Set-StrictMode -Version Latest

# robocopy options shared by the real mirror and the -WhatIf listing.
# index.md is repo-owned (the home page) and must survive /MIR purging.
$script:RobocopyFilters = @('/XD', '.obsidian', '.trash', '/XF', 'index.md', 'desktop.ini', 'Thumbs.db')

function Assert-PublishDir {
    param([string]$PublishDir)
    if (-not (Test-Path -LiteralPath $PublishDir -PathType Container)) {
        throw "Cartella Publish non trovata: $PublishDir"
    }
    if (-not @(Get-PublishNoteFiles -PublishDir $PublishDir).Count) {
        throw "Nessuna nota .md in ${PublishDir}: mi fermo per non svuotare il sito."
    }
}

function Sync-PublishContent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$PublishDir,
        [Parameter(Mandatory)][string]$ContentDir
    )
    Assert-PublishDir -PublishDir $PublishDir
    New-Item -ItemType Directory -Force $ContentDir | Out-Null
    & robocopy $PublishDir $ContentDir /MIR /NJH /NJS /NP /NFL /NDL @script:RobocopyFilters | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy fallito (exit code $LASTEXITCODE)" }
}

function Test-UnpushedCommits {
    param([string]$RepoDir)
    $n = & git -C $RepoDir rev-list --count 'origin/main..HEAD' 2>$null
    if ($LASTEXITCODE -ne 0) { return $true }   # origin/main unknown: assume there is something to push
    [int]$n -gt 0
}

function Push-Publish {
    param([string]$RepoDir)
    & git -C $RepoDir push origin HEAD 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "ERRORE: push fallito. Il commit locale resta: controlla rete/credenziali e rilancia lo script."
        return 2
    }
    return 0
}

# Brings the local main up to date before the manifest is read and the mirror starts. Without --autostash:
# uncommitted changes outside content/ stop the pull and are reported, never stashed behind the user's back.
# A pull that stops on a conflict is rolled back, so a failed pull never leaves the repo mid-rebase.
function Update-RepoFromOrigin {
    param([string]$RepoDir)
    $output = & git -C $RepoDir pull --rebase 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "ERRORE: git pull --rebase fallito:"
        foreach ($line in $output) { Write-Host "  $line" }
        $inProgress = foreach ($name in 'rebase-merge', 'rebase-apply') {
            $path = (& git -C $RepoDir rev-parse --git-path $name 2>$null | Select-Object -First 1)
            if ($path) {
                if (-not [IO.Path]::IsPathRooted($path)) { $path = Join-Path $RepoDir $path }
                Test-Path -LiteralPath $path
            }
        }
        if ($inProgress -contains $true) {
            & git -C $RepoDir rebase --abort 2>&1 | Out-Null
            Write-Host "Rebase annullato: il repo e' tornato com'era prima del pull."
        }
        return 2
    }
    return 0
}

function Invoke-Publish {
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([int])]
    param(
        [Parameter(Mandatory)][string]$PublishDir,
        [Parameter(Mandatory)][string]$RepoDir
    )

    $contentDir = Join-Path $RepoDir 'content'
    $manifestPath = Join-Path $RepoDir 'scripts/image-manifest.json'
    $manifestPathspec = @('content', 'scripts/image-manifest.json')

    try { Assert-PublishDir -PublishDir $PublishDir }
    catch { Write-Host "ERRORE: $($_.Exception.Message)"; return 1 }

    $result = Test-PublishNotes -PublishDir $PublishDir
    foreach ($w in $result.Warnings) { Write-Host "AVVISO: $w" }
    if ($result.Errors.Count) {
        foreach ($e in $result.Errors) { Write-Host "ERRORE: $e" }
        Write-Host "Pubblicazione annullata: correggi gli errori sopra."
        return 1
    }

    $images = @(Get-ConvertibleImages -PublishDir $PublishDir)
    if ($images.Count -and -not (Test-ImageToolAvailable)) {
        Write-Host "ERRORE: ImageMagick non trovato (comando 'magick'). Installa con: winget install ImageMagick.ImageMagick"
        return 1
    }

    if ($WhatIfPreference) {
        Write-Host "[WhatIf] Modifiche previste in content/ (nessun file toccato):"
        & robocopy $PublishDir $contentDir /MIR /L /NJH /NJS /NP /NDL @script:RobocopyFilters |
            Where-Object { $_.Trim() } | ForEach-Object { Write-Host "  $($_.Trim())" }
        if ($images.Count) {
            Write-Host "[WhatIf] Immagini da convertire in WebP:"
            $images | ForEach-Object { Write-Host "  $_" }
        }
        return 0
    }

    $branch = (& git -C $RepoDir rev-parse --abbrev-ref HEAD 2>$null)
    if ($branch -ne 'main') {
        Write-Host "ERRORE: il repo e' sul branch '$branch': passa a 'main' (e' il branch che fa partire il deploy)."
        return 2
    }

    $rc = Update-RepoFromOrigin -RepoDir $RepoDir
    if ($rc -ne 0) { return $rc }

    $stagingDir = Join-Path ([IO.Path]::GetTempPath()) "publish-staging-$([guid]::NewGuid().ToString('N'))"
    try {
        $manifest = Read-ImageManifest -Path $manifestPath
        $staging = Build-PublishStaging -PublishDir $PublishDir -StagingDir $stagingDir -ContentDir $contentDir `
            -Manifest $manifest -RobocopyFilters $script:RobocopyFilters
        Sync-PublishContent -PublishDir $stagingDir -ContentDir $contentDir
        # Written even when empty: the pathspec below must always match a file.
        Write-ImageManifest -Path $manifestPath -Manifest $staging.Manifest
    }
    catch {
        Write-Host "ERRORE: $($_.Exception.Message)"
        return 2
    }
    finally {
        if (Test-Path -LiteralPath $stagingDir) { Remove-Item -LiteralPath $stagingDir -Recurse -Force -ErrorAction SilentlyContinue }
    }
    if ($staging.Converted.Count -or $staging.Reused.Count) {
        Write-Host "Immagini WebP: $($staging.Converted.Count) convertite, $($staging.Reused.Count) riusate dal manifest."
    }

    & git -C $RepoDir add -A -- @manifestPathspec 2>&1 | Out-Null
    & git -C $RepoDir diff --cached --quiet -- @manifestPathspec 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        if (-not (Test-UnpushedCommits -RepoDir $RepoDir)) { Write-Host "Nessuna modifica da pubblicare."; return 0 }
        Write-Host "Nessuna nuova modifica, ma ci sono commit non ancora inviati: li invio."
        $rc = Push-Publish -RepoDir $RepoDir
        if ($rc -eq 0) { Write-Host "Pubblicato." }
        return $rc
    }

    $changes = @(& git -C $RepoDir diff --cached --name-status -- @manifestPathspec)
    Write-Host "File che diventano pubblici:"
    $changes | ForEach-Object { Write-Host "  $_" }

    $updated = @($changes | Where-Object { $_ -match '^[AMR]\S*\t.*\.md$' }).Count
    $removed = @($changes | Where-Object { $_ -match '^D\t.*\.md$' }).Count
    $message = "publish: $updated aggiornate, $removed rimosse"

    & git -C $RepoDir commit -m $message -- @manifestPathspec 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Host "ERRORE: git commit fallito."; return 2 }

    $rc = Push-Publish -RepoDir $RepoDir
    if ($rc -eq 0) { Write-Host "Pubblicato: $message" }
    return $rc
}
