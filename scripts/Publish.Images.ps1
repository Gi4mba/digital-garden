Set-StrictMode -Version Latest

$script:ImageParamsLossless = 'webp-lossless-1600'
$script:ImageParamsQ80 = 'webp-q80-1600'

function Test-ImageToolAvailable {
    [CmdletBinding()]
    param()
    [bool](Get-Command magick -ErrorAction SilentlyContinue)
}

# Conversion settings identity for a source extension (with or without the dot, any case).
# Stored in the manifest: a change of settings re-converts the images that used the old ones.
function Get-ImageParamsKey {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Extension)

    switch ($Extension.TrimStart('.').ToLowerInvariant()) {
        'png' { $script:ImageParamsLossless }
        { $_ -in @('jpg', 'jpeg') } { $script:ImageParamsQ80 }
        default { $null }
    }
}

function Convert-ImageToWebp {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination,
        [Parameter(Mandatory)][string]$ParamsKey
    )

    $encode = switch ($ParamsKey) {
        $script:ImageParamsLossless { @('-define', 'webp:lossless=true') }
        $script:ImageParamsQ80 { @('-quality', '80') }
        default { throw "Parametri di conversione sconosciuti: $ParamsKey" }
    }

    $dir = Split-Path -Parent $Destination
    if ($dir) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    # A leftover file must not pass for the output of this run.
    if (Test-Path -LiteralPath $Destination) { Remove-Item -LiteralPath $Destination -Force }

    $output = & magick $Source -auto-orient -strip -resize '1600x>' @encode $Destination 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "magick ha fallito su ${Source} (codice $LASTEXITCODE): $($output -join ' ')"
    }
    if (-not (Test-Path -LiteralPath $Destination -PathType Leaf)) {
        throw "magick non ha prodotto il file atteso: $Destination"
    }
}

# Manifest: WebP relative path (with /) -> @{ sha256; params }. A missing file is an empty manifest.
function Read-ImageManifest {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return @{} }
    $json = [IO.File]::ReadAllText($Path).TrimStart([char]0xFEFF)
    if ([string]::IsNullOrWhiteSpace($json)) { return @{} }
    $manifest = $json | ConvertFrom-Json -AsHashtable
    if ($manifest -isnot [hashtable]) { throw "Manifest non valido: $Path" }
    $manifest
}

# Deterministic output (ordinal key order, 2-space indent, LF, UTF-8 without BOM, final newline), so the
# file only shows up in git when something really changed.
function Write-ImageManifest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][hashtable]$Manifest
    )

    $quote = { param([string]$s) ConvertTo-Json -InputObject $s -Compress }
    $keys = [string[]]@($Manifest.Keys)
    [Array]::Sort($keys, [StringComparer]::Ordinal)

    $entries = foreach ($key in $keys) {
        $entry = $Manifest[$key]
        "  $(& $quote $key): {`n    `"sha256`": $(& $quote ([string]$entry.sha256)),`n    `"params`": $(& $quote ([string]$entry.params))`n  }"
    }
    $json = if ($keys.Count) { "{`n" + ($entries -join ",`n") + "`n}`n" } else { "{}`n" }

    $dir = Split-Path -Parent $Path
    if ($dir) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [IO.File]::WriteAllText($Path, $json, [Text.UTF8Encoding]::new($false))
}

# Rewrites the extension of every reference (frontmatter image:, ![[...]] and ![](...) embeds) whose file is
# in $Converted (keys: full paths of the originals in Publish). Everything else is left byte-for-byte:
# only the extension characters are replaced, so aliases, anchors, titles, line endings and BOM survive.
# Embeds in code are skipped because Get-NoteImageEmbeds already ignores them.
function Update-ImageReferences {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text,
        [Parameter(Mandatory)][string]$NoteRel,
        [Parameter(Mandatory)][string]$PublishRoot,
        [Parameter(Mandatory)][hashtable]$Converted
    )

    # Keys are normalized the same way Resolve-ImagePath normalizes its result, so callers may pass mixed
    # separators or dot segments.
    $lookup = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($key in $Converted.Keys) { [void]$lookup.Add([IO.Path]::GetFullPath([string]$key)) }
    if (-not $lookup.Count) { return $Text }
    $root = $PublishRoot.TrimEnd('\', '/')
    $extPattern = '\.(png|jpe?g)$'
    $edits = [System.Collections.Generic.List[object]]::new()

    # Frontmatter cover: resolved from the Publish root, like Test-PublishNotes does.
    $fm = [regex]::Match($Text, '\A\uFEFF?---[ \t]*\r?\n(?<fm>.*?)\r?\n---[ \t]*(?:\r?\n|\z)', 'Singleline')
    if ($fm.Success) {
        $block = $fm.Groups['fm']
        $line = [regex]::Match($block.Value, '(?im)^image[ \t]*:[ \t]*(?<q>["'']?)(?<v>[^\r\n]*?)\k<q>[ \t]*\r?$')
        if ($line.Success) {
            $value = $line.Groups['v']
            $ext = [regex]::Match($value.Value, $extPattern, 'IgnoreCase')
            if ($ext.Success) {
                $full = [IO.Path]::GetFullPath((Join-Path $root $value.Value))
                if ($lookup.Contains($full)) {
                    $edits.Add([pscustomobject]@{ Index = $block.Index + $value.Index + $ext.Index; Length = $ext.Length })
                }
            }
        }
    }

    foreach ($embed in Get-NoteImageEmbeds -Body $Text) {
        $ext = [regex]::Match($embed.Target, $extPattern, 'IgnoreCase')
        if (-not $ext.Success) { continue }
        $full = Resolve-ImagePath -PublishRoot $root -NoteRel $NoteRel -Embed $embed
        if (-not $full -or -not $lookup.Contains($full)) { continue }
        $edits.Add([pscustomobject]@{ Index = $embed.ExtIndex; Length = $ext.Length })
    }

    $result = $Text
    foreach ($edit in ($edits | Sort-Object Index -Descending)) {
        $result = $result.Substring(0, $edit.Index) + '.webp' + $result.Substring($edit.Index + $edit.Length)
    }
    $result
}

# PNG/JPG/JPEG files in Publish (case-insensitive extension), as paths relative to the root with /, sorted
# ordinally. .obsidian and .trash are skipped like everywhere else. Wrap the call in @() to get an array
# even for zero or one result.
function Get-ConvertibleImages {
    [CmdletBinding()]
    [OutputType([string[]])]
    param([Parameter(Mandatory)][string]$PublishDir)

    $root = (Resolve-Path -LiteralPath $PublishDir).Path.TrimEnd('\', '/')
    $rels = [string[]]@(
        Get-ChildItem -LiteralPath $root -Recurse -File |
            Where-Object { $_.Extension -match '^\.(png|jpe?g)$' } |
            ForEach-Object { $_.FullName.Substring($root.Length).TrimStart('\', '/') -replace '\\', '/' } |
            Where-Object { -not (($_ -split '/') | Where-Object { $script:ExcludedDirs -contains $_ }) }
    )
    [Array]::Sort($rels, [StringComparer]::Ordinal)
    $rels
}

# Copies Publish into $StagingDir (robocopy with the caller's filters), turns every PNG/JPG/JPEG into a
# <stem>.webp next to it (reusing the WebP already in $ContentDir when the manifest says hash and params
# are unchanged), drops the originals from the staging copy and rewrites the references in the staged
# notes. Publish itself is only read. Converted/Reused list the originals (relative paths with /);
# Manifest holds only the images present in this run, keyed by the WebP relative path.
function Build-PublishStaging {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$PublishDir,
        [Parameter(Mandatory)][string]$StagingDir,
        [Parameter(Mandatory)][string]$ContentDir,
        [Parameter(Mandatory)][hashtable]$Manifest,
        [string[]]$RobocopyFilters = @()
    )

    $publishRoot = (Resolve-Path -LiteralPath $PublishDir).Path.TrimEnd('\', '/')
    New-Item -ItemType Directory -Force $StagingDir | Out-Null
    $stagingRoot = (Resolve-Path -LiteralPath $StagingDir).Path.TrimEnd('\', '/')

    & robocopy $publishRoot $stagingRoot /MIR /NJH /NJS /NP /NFL /NDL @RobocopyFilters | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy fallito (exit code $LASTEXITCODE)" }

    $converted = [System.Collections.Generic.List[string]]::new()
    $reused = [System.Collections.Generic.List[string]]::new()
    $newManifest = @{}
    $convertedFull = @{}

    foreach ($rel in @(Get-ConvertibleImages -PublishDir $publishRoot)) {
        $source = [IO.Path]::GetFullPath((Join-Path $publishRoot $rel))
        $webpRel = [IO.Path]::ChangeExtension($rel, '.webp')
        $paramsKey = Get-ImageParamsKey -Extension ([IO.Path]::GetExtension($rel))
        $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash.ToLowerInvariant()

        $stagedOriginal = Join-Path $stagingRoot $rel
        $stagedWebp = Join-Path $stagingRoot $webpRel
        if (Test-Path -LiteralPath $stagedWebp) {
            throw "Esiste gia' un file con il nome di destinazione '$webpRel': impossibile convertire '$rel'."
        }

        $entry = $Manifest[$webpRel]
        $cached = Join-Path $ContentDir $webpRel
        $canReuse = $Manifest.ContainsKey($webpRel) -and
            $entry -is [System.Collections.IDictionary] -and
            $entry['sha256'] -ceq $hash -and
            $entry['params'] -ceq $paramsKey -and
            (Test-Path -LiteralPath $cached -PathType Leaf)

        if ($canReuse) {
            Copy-Item -LiteralPath $cached -Destination $stagedWebp
            $reused.Add($rel)
        } else {
            Convert-ImageToWebp -Source $source -Destination $stagedWebp -ParamsKey $paramsKey
            $converted.Add($rel)
        }
        Remove-Item -LiteralPath $stagedOriginal -Force

        $newManifest[$webpRel] = @{ sha256 = $hash; params = $paramsKey }
        $convertedFull[$source] = $true
    }

    if ($convertedFull.Count) {
        $utf8 = [Text.UTF8Encoding]::new($false)
        foreach ($note in Get-ChildItem -LiteralPath $stagingRoot -Recurse -File -Filter '*.md') {
            $noteRel = $note.FullName.Substring($stagingRoot.Length).TrimStart('\', '/') -replace '\\', '/'
            # GetString keeps a BOM as U+FEFF (ReadAllText would swallow it) so the rewrite preserves it.
            $text = $utf8.GetString([IO.File]::ReadAllBytes($note.FullName))
            $updated = Update-ImageReferences -Text $text -NoteRel $noteRel -PublishRoot $publishRoot -Converted $convertedFull
            if (-not [string]::Equals($updated, $text, [StringComparison]::Ordinal)) {
                [IO.File]::WriteAllText($note.FullName, $updated, $utf8)
            }
        }
    }

    [pscustomobject]@{
        Converted = [string[]]$converted.ToArray()
        Reused    = [string[]]$reused.ToArray()
        Manifest  = $newManifest
    }
}

# Safety net for Invoke-Publish: PNG/JPG originals are dropped from the staged copy, so a reference the
# parser does not recognise (<img>, a link with ? or # after the extension, a link without !) would be
# published broken. Runs the same rewrite the staging step does and reports every note that still names a
# convertible image afterwards. Returns one message per (note, image name); empty when all is well.
function Get-UnconvertedImageReferences {
    [CmdletBinding()]
    [OutputType([string[]])]
    param([Parameter(Mandatory)][string]$PublishDir)

    $root = (Resolve-Path -LiteralPath $PublishDir).Path.TrimEnd('\', '/')
    $images = @(Get-ConvertibleImages -PublishDir $root)
    if (-not $images.Count) { return @() }

    # Same key convention as Build-PublishStaging.
    $converted = @{}
    foreach ($rel in $images) { $converted[[IO.Path]::GetFullPath((Join-Path $root $rel))] = $true }

    # Distinct leaf names, each as a pattern: the name must stand alone between reference delimiters, so
    # 'a.png' does not match inside 'data.png' or after the rewrite to 'a.webp'. A space may be %20.
    $patterns = foreach ($leaf in @($images | ForEach-Object { ($_ -split '/')[-1] } | Sort-Object -Unique)) {
        [pscustomobject]@{
            Leaf  = $leaf
            Regex = [regex]::new(
                '(?i)(?<=^|[\s/\[\(<"''=|])' + ([regex]::Escape($leaf) -replace '\\ ', '(?: |%20)') + '(?=$|[\s\]\)>"''|#?\\])')
        }
    }

    $utf8 = [Text.UTF8Encoding]::new($false)
    $messages = [System.Collections.Generic.List[string]]::new()
    foreach ($note in @(Get-PublishNoteFiles -PublishDir $root)) {
        $noteRel = $note.FullName.Substring($root.Length).TrimStart('\', '/') -replace '\\', '/'
        $text = $utf8.GetString([IO.File]::ReadAllBytes($note.FullName))
        $updated = Update-ImageReferences -Text $text -NoteRel $noteRel -PublishRoot $root -Converted $converted
        $masked = Hide-CodeSpans -Text $updated
        foreach ($p in $patterns) {
            if ($p.Regex.IsMatch($masked)) {
                $messages.Add("${noteRel}: riferimento a '$($p.Leaf)' in una forma che non diventa WebP (es. <img>, link con # o ?, link senza !): il sito mostrerebbe un'immagine rotta. Usa ![[...]] o ![](...)")
            }
        }
    }
    [string[]]$messages.ToArray()
}
