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
    $fm = [regex]::Match($Text, '\A﻿?---[ \t]*\r?\n(?<fm>.*?)\r?\n---[ \t]*(?:\r?\n|\z)', 'Singleline')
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
