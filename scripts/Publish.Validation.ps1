Set-StrictMode -Version Latest

$script:MaxPinned = 4
$script:ExcludedDirs = @('.obsidian', '.trash')

function Read-NoteFrontmatter {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path)

    $fm = @{}
    $text = [IO.File]::ReadAllText($Path).TrimStart([char]0xFEFF)
    $lines = $text -split "`r?`n"
    if ($lines.Count -eq 0 -or $lines[0].TrimEnd() -ne '---') { return $fm }

    for ($i = 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i].TrimEnd() -eq '---') { break }
        if ($lines[$i] -match '^([A-Za-z_][\w-]*)\s*:\s*(.*)$') {
            $value = $Matches[2].Trim()
            if ($value.Length -ge 2 -and $value[0] -eq $value[-1] -and ($value[0] -eq '"' -or $value[0] -eq "'")) {
                $value = $value.Substring(1, $value.Length - 2)
            }
            $fm[$Matches[1].ToLowerInvariant()] = $value
        }
    }
    $fm
}

# Keys whose unquoted value YAML reads as a nested mapping (": " inside, or ":" at the end).
# The parser above tolerates them, but Quartz uses a real YAML parser and the build fails.
function Get-FrontmatterYamlIssues {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path)

    $lines = [IO.File]::ReadAllText($Path).TrimStart([char]0xFEFF) -split "`r?`n"
    if ($lines.Count -eq 0 -or $lines[0].TrimEnd() -ne '---') { return @() }
    $keys = for ($i = 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i].TrimEnd() -eq '---') { break }
        if ($lines[$i] -match '^([A-Za-z_][\w-]*)\s*:\s*(.+?)\s*$') {
            # Save both groups now: the -match below overwrites $Matches.
            $key = $Matches[1].ToLowerInvariant()
            $value = $Matches[2]
            $quotedOrFlow = $value[0] -in @('"', "'", '[', '{')
            if (-not $quotedOrFlow -and ($value.Contains(': ') -or $value.EndsWith(':'))) { $key }
        }
    }
    @($keys)
}

function Get-PublishNoteFiles {
    param([string]$PublishDir)
    $root = (Resolve-Path -LiteralPath $PublishDir).Path.TrimEnd('\', '/')
    Get-ChildItem -LiteralPath $root -Recurse -File -Filter '*.md' | Where-Object {
        $rel = $_.FullName.Substring($root.Length).TrimStart('\', '/')
        $segments = $rel -split '[\\/]'
        -not ($segments | Where-Object { $script:ExcludedDirs -contains $_ })
    }
}

# The text with fenced and inline code blanked to spaces of the same length (line breaks are kept), so
# offsets found in the result are valid offsets in the original text.
function Hide-CodeSpans {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text = '')

    $blank = { param($m) [regex]::Replace($m.Value, '[^\r\n]', ' ') }
    # Fences only count at the start of a line (up to 3 spaces of indent): an inline ``` in prose is not one.
    $masked = [regex]::Replace($Text, '(?ms)^[ \t]{0,3}(```|~~~).*?(^[ \t]{0,3}\1|\z)', $blank)
    [regex]::Replace($masked, '(?<!`)(`+)(?!`)[^\n]*?(?<!`)\1(?!`)', $blank)
}

# Image embeds in a note body: ![[name|size]] and ![alt](path "title"). Fenced and inline code are
# ignored, remote (http/https/data) targets are dropped, only image extensions are kept.
# ExtIndex is the offset of the target's extension (dot included) in $Body.
function Get-NoteImageEmbeds {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Body = '')

    $imageExt = '\.(png|jpe?g|webp|gif|svg)$'
    $text = Hide-CodeSpans -Text $Body

    $found = [System.Collections.Generic.List[object]]::new()

    foreach ($m in [regex]::Matches($text, '!\[\[([^\]]+)\]\]')) {
        # '\|' is the table form of the alias separator: the backslash is not part of the target.
        $part = (($m.Groups[1].Value -split '\\?\|')[0] -split '#')[0]
        $target = $part.Trim()
        if ($target -notmatch $imageExt) { continue }
        $end = $m.Groups[1].Index + ($part.Length - $part.TrimStart().Length) + $target.Length
        $found.Add([pscustomobject]@{ Index = $m.Index; Kind = 'wiki'; Target = $target; ExtIndex = $end - ($target.Length - $target.LastIndexOf('.')) })
    }

    $mdPattern = '!\[[^\]]*\]\(\s*(?:<([^>]*)>|([^)\s]+))(?:\s+(?:"[^"]*"|''[^'']*''))?\s*\)'
    foreach ($m in [regex]::Matches($text, $mdPattern)) {
        $group = if ($m.Groups[1].Success) { $m.Groups[1] } else { $m.Groups[2] }
        $target = [uri]::UnescapeDataString($group.Value.Trim())
        if ($target -match '^(https?:|data:)' -or $target -notmatch $imageExt) { continue }
        $end = $group.Index + ($group.Value.Length - $group.Value.TrimStart().Length) + $group.Value.Trim().Length
        $found.Add([pscustomobject]@{ Index = $m.Index; Kind = 'md'; Target = $target; ExtIndex = $end - ($target.Length - $target.LastIndexOf('.')) })
    }

    @($found | Sort-Object Index | ForEach-Object { [pscustomobject]@{ Kind = $_.Kind; Target = $_.Target; ExtIndex = $_.ExtIndex } })
}

# Full path of the file an embed points to, or $null. Never resolves outside the Publish root.
#   wikilink without separators -> first file with that name anywhere in Publish (case-insensitive)
#   wikilink with separators    -> relative to the Publish root
#   markdown                    -> relative to the note's folder, then to the Publish root, then (bare
#                                  file name) by name anywhere in Publish like a wikilink
function Resolve-ImagePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$PublishRoot,
        [Parameter(Mandatory)][string]$NoteRel,
        [Parameter(Mandatory)][pscustomobject]$Embed
    )

    $root = $PublishRoot.TrimEnd('\', '/')
    $target = $Embed.Target -replace '\\', '/'
    $sep = [IO.Path]::DirectorySeparatorChar

    $inRoot = {
        param($relBase)
        $full = [IO.Path]::GetFullPath([IO.Path]::Combine($root, $relBase, $target))
        if ($full.StartsWith($root + $sep, [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $full -PathType Leaf)) { $full }
    }

    if ($Embed.Kind -eq 'wiki') {
        if ($target.Contains('/')) { return & $inRoot '' }
        $hit = Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
            $_.Name -ieq $target -and -not (($_.FullName.Substring($root.Length).TrimStart('\', '/') -split '[\\/]') | Where-Object { $script:ExcludedDirs -contains $_ })
        } | Sort-Object FullName | Select-Object -First 1
        if ($hit) { return $hit.FullName }
        return $null
    }

    $noteDir = Split-Path -Parent ($NoteRel -replace '\\', '/')
    $path = & $inRoot $noteDir
    if (-not $path) { $path = & $inRoot '' }
    if ($path) { return $path }
    # Shortest-path links (![](Pasted%20image%20x.png)) name the file only: search by name like a wikilink.
    if (-not $target.Contains('/')) { return Resolve-ImagePath -PublishRoot $root -NoteRel $NoteRel -Embed ([pscustomobject]@{ Kind = 'wiki'; Target = $target; ExtIndex = 0 }) }
    $null
}

function Test-PublishNotes {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$PublishDir)

    $root = (Resolve-Path -LiteralPath $PublishDir).Path.TrimEnd('\', '/')
    $errors = [System.Collections.Generic.List[string]]::new()
    $warnings = [System.Collections.Generic.List[string]]::new()
    $notes = [System.Collections.Generic.List[object]]::new()

    $files = @(Get-PublishNoteFiles -PublishDir $root)
    $stems = @{}
    foreach ($f in $files) { $stems[[IO.Path]::GetFileNameWithoutExtension($f.Name).ToLowerInvariant()] = $true }

    foreach ($f in $files) {
        $rel = ($f.FullName.Substring($root.Length).TrimStart('\', '/')) -replace '\\', '/'
        $fm = Read-NoteFrontmatter -Path $f.FullName
        $get = { param($k) if ($fm.ContainsKey($k)) { $fm[$k] } else { '' } }
        $title = & $get 'title'
        $description = & $get 'description'
        $image = & $get 'image'
        $date = & $get 'date'

        foreach ($key in Get-FrontmatterYamlIssues -Path $f.FullName) {
            $errors.Add("${rel}: campo '$key' non valido per Quartz (contiene ': ' o finisce con ':'): metti il valore tra virgolette")
        }

        foreach ($pair in @(@('title', $title), @('description', $description), @('image', $image))) {
            if ([string]::IsNullOrWhiteSpace($pair[1])) { $errors.Add("${rel}: campo '$($pair[0])' mancante") }
        }

        if (-not [string]::IsNullOrWhiteSpace($image)) {
            $imgPath = [IO.Path]::GetFullPath((Join-Path $root $image))
            if (-not $imgPath.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
                $errors.Add("${rel}: immagine fuori da Publish: $image")
            }
            elseif (-not (Test-Path -LiteralPath $imgPath -PathType Leaf)) {
                $errors.Add("${rel}: immagine non trovata: $image")
            }
        }

        if ([string]::IsNullOrWhiteSpace($date)) {
            $warnings.Add("${rel}: campo 'date' mancante")
            $date = $null
        }
        else {
            $parsed = [datetime]::MinValue
            if (-not [datetime]::TryParseExact($date, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$parsed)) {
                $warnings.Add("${rel}: campo 'date' non valido (atteso yyyy-MM-dd): $date")
            }
        }

        $body = [IO.File]::ReadAllText($f.FullName)
        foreach ($m in [regex]::Matches($body, '(?<!!)\[\[([^\]]+)\]\]')) {
            $target = ($m.Groups[1].Value -split '\\?\|')[0]
            $target = ($target -split '#')[0].Trim()
            if ($target -eq '') { continue }
            $leaf = ($target -split '[\\/]')[-1].ToLowerInvariant()
            if (-not $stems.ContainsKey($leaf)) {
                $warnings.Add("${rel}: link a '$target' non pubblicato")
            }
        }

        foreach ($embed in Get-NoteImageEmbeds -Body $body) {
            if (-not (Resolve-ImagePath -PublishRoot $root -NoteRel $rel -Embed $embed)) {
                $errors.Add("${rel}: immagine nel corpo non trovata: $($embed.Target)")
            }
        }

        $notes.Add([pscustomobject]@{
                Path        = $rel
                Title       = $title
                Description = $description
                Image       = $image
                Date        = $date
                Pinned      = ((& $get 'pinned') -ieq 'true')
            })
    }

    # PNG/JPG sources are published as <stem>.webp next to the original: two sources (or a source and an
    # existing .webp) with the same destination would overwrite each other.
    $allFiles = @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
            -not (($_.FullName.Substring($root.Length).TrimStart('\', '/') -split '[\\/]') | Where-Object { $script:ExcludedDirs -contains $_ })
        } | ForEach-Object { ($_.FullName.Substring($root.Length).TrimStart('\', '/')) -replace '\\', '/' } | Sort-Object)
    $existingWebp = @{}
    foreach ($relFile in @($allFiles | Where-Object { $_ -imatch '\.webp$' })) { $existingWebp[$relFile.ToLowerInvariant()] = $relFile }
    $claimed = @{}
    foreach ($relFile in @($allFiles | Where-Object { $_ -imatch '\.(png|jpe?g)$' })) {
        $key = (($relFile -replace '\.[^./]+$', '') + '.webp').ToLowerInvariant()
        if ($existingWebp.ContainsKey($key)) { $errors.Add("collisione: $relFile e $($existingWebp[$key]) diventerebbero lo stesso WebP") }
        elseif ($claimed.ContainsKey($key)) { $errors.Add("collisione: $($claimed[$key]) e $relFile diventerebbero lo stesso WebP") }
        else { $claimed[$key] = $relFile }
    }

    $pinned = @($notes | Where-Object { $_.Pinned })
    if ($pinned.Count -gt $script:MaxPinned) {
        $errors.Add("Publish: piu' di $($script:MaxPinned) note con pinned: true ($($pinned.Count)): " + (($pinned | ForEach-Object Path) -join ', '))
    }

    [pscustomobject]@{
        Errors   = [string[]]$errors.ToArray()
        Warnings = [string[]]$warnings.ToArray()
        Notes    = $notes.ToArray()
    }
}
