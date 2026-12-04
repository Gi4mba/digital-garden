BeforeDiscovery {
    # -Skip is evaluated at discovery, before BeforeAll runs: the check cannot use the script's own functions.
    $script:hasMagick = [bool](Get-Command magick -ErrorAction SilentlyContinue)
}

BeforeAll {
    . (Join-Path $PSScriptRoot '..' 'scripts' 'Publish.Validation.ps1')
    . (Join-Path $PSScriptRoot '..' 'scripts' 'Publish.Images.ps1')

    function New-TestFile {
        param([string]$Root, [string]$Rel, [string]$Text = 'x')
        $p = Join-Path $Root $Rel
        New-Item -ItemType Directory -Force (Split-Path $p) | Out-Null
        [IO.File]::WriteAllText($p, $Text)
        $p
    }
}

Describe 'Get-ImageParamsKey' {
    It 'maps <Ext> to <Key>' -ForEach @(
        @{ Ext = 'png'; Key = 'webp-lossless-1600' }
        @{ Ext = '.PNG'; Key = 'webp-lossless-1600' }
        @{ Ext = 'jpg'; Key = 'webp-q80-1600' }
        @{ Ext = '.JPEG'; Key = 'webp-q80-1600' }
        @{ Ext = 'webp'; Key = $null }
        @{ Ext = 'gif'; Key = $null }
        @{ Ext = 'svg'; Key = $null }
    ) {
        Get-ImageParamsKey -Extension $Ext | Should -Be $Key
    }
}

Describe 'Image manifest' {
    It 'Write-ImageManifest writes sorted keys, LF, no BOM and a final newline' {
        $path = Join-Path $TestDrive 'manifest.json'
        Write-ImageManifest -Path $path -Manifest @{
            'img/b.webp' = @{ sha256 = 'bb'; params = 'webp-q80-1600' }
            'img/a.webp' = @{ sha256 = 'aa'; params = 'webp-lossless-1600' }
        }
        $bytes = [IO.File]::ReadAllBytes($path)
        $text = [Text.Encoding]::UTF8.GetString($bytes)
        ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) | Should -BeFalse
        $text | Should -Not -Match "`r"
        $text.IndexOf('img/a.webp') | Should -BeLessThan $text.IndexOf('img/b.webp')
        $text.EndsWith("`n") | Should -BeTrue
    }

    It 'Read-ImageManifest round-trips what Write-ImageManifest wrote' {
        $path = Join-Path $TestDrive 'roundtrip.json'
        Write-ImageManifest -Path $path -Manifest @{
            'img/a.webp' = @{ sha256 = 'aa'; params = 'webp-lossless-1600' }
            'img/b.webp' = @{ sha256 = 'bb'; params = 'webp-q80-1600' }
        }
        $manifest = Read-ImageManifest -Path $path
        $manifest.Count | Should -Be 2
        $manifest['img/a.webp'].sha256 | Should -Be 'aa'
        $manifest['img/b.webp'].params | Should -Be 'webp-q80-1600'
    }

    It 'reads a missing manifest as empty' {
        $manifest = Read-ImageManifest -Path (Join-Path $TestDrive 'missing.json')
        $manifest | Should -BeOfType ([hashtable])
        $manifest.Count | Should -Be 0
    }
}

Describe 'Update-ImageReferences' {
    BeforeAll {
        $script:pub = Join-Path $TestDrive 'pub'
        New-TestFile $script:pub 'img/p.png' | Out-Null
        New-TestFile $script:pub 'img/q.webp' | Out-Null
        $script:converted = @{ (Join-Path $script:pub 'img/p.png') = $true }
    }

    It 'Update-ImageReferences rewrites frontmatter image and both embed kinds, keeping the alias' {
        $text = "---`ntitle: T`nimage: img/p.png`n---`n![a](img/p.png)`n![[p.png|400]]`n"
        $out = Update-ImageReferences -Text $text -NoteRel 'n.md' -PublishRoot $script:pub -Converted $script:converted
        $out | Should -BeExactly "---`ntitle: T`nimage: img/p.webp`n---`n![a](img/p.webp)`n![[p.webp|400]]`n"
    }

    It 'Update-ImageReferences leaves unconverted targets, code blocks and CRLF byte-identical' {
        $fence = '```'
        $text = "---`r`ntitle: T`r`nimage: img/q.webp`r`n---`r`n![[q.webp]]`r`n${fence}md`r`n![[p.png]]`r`n${fence}`r`nInline ``![[p.png]]`` end`r`n![[gone.png]]`r`n"
        $out = Update-ImageReferences -Text $text -NoteRel 'n.md' -PublishRoot $script:pub -Converted $script:converted
        $out | Should -BeExactly $text
    }

    It 'Update-ImageReferences accepts Converted keys that are not normalized' {
        $converted = @{ (Join-Path $script:pub 'img/../img/p.png') = $true }
        $out = Update-ImageReferences -Text "![[p.png]]`n![a](img/p.png)`n" -NoteRel 'n.md' -PublishRoot $script:pub -Converted $converted
        $out | Should -BeExactly "![[p.webp]]`n![a](img/p.webp)`n"
    }

    It 'Update-ImageReferences rewrites the table form of an alias (\|) and keeps the backslash' {
        $out = Update-ImageReferences -Text '| ![[p.png\|300]] | x |' -NoteRel 'n.md' -PublishRoot $script:pub -Converted $script:converted
        $out | Should -BeExactly '| ![[p.webp\|300]] | x |'
    }

    It 'Update-ImageReferences rewrites a %-encoded markdown target and a CRLF frontmatter image' {
        New-TestFile $script:pub 'img/my pic.png' | Out-Null
        $converted = @{ (Join-Path $script:pub 'img/my pic.png') = $true; (Join-Path $script:pub 'img/p.png') = $true }
        $text = "---`r`ntitle: T`r`nimage: img/p.png`r`n---`r`n![x](img/my%20pic.png)`r`n"
        $out = Update-ImageReferences -Text $text -NoteRel 'n.md' -PublishRoot $script:pub -Converted $converted
        $out | Should -BeExactly "---`r`ntitle: T`r`nimage: img/p.webp`r`n---`r`n![x](img/my%20pic.webp)`r`n"
    }
}

Describe 'Convert-ImageToWebp' {
    It 'Convert-ImageToWebp resizes to 1600 and writes a WebP' -Skip:(-not $script:hasMagick) {
        $src = Join-Path $TestDrive 'wide.png'
        $dst = Join-Path $TestDrive 'out' 'wide.webp'
        & magick -size 3000x1000 xc:red $src
        Convert-ImageToWebp -Source $src -Destination $dst -ParamsKey (Get-ImageParamsKey -Extension 'png')

        (& magick identify -format '%w' $dst) | Should -Be '1600'
        $head = [IO.File]::ReadAllBytes($dst)[0..11]
        [Text.Encoding]::ASCII.GetString($head[0..3]) | Should -Be 'RIFF'
        [Text.Encoding]::ASCII.GetString($head[8..11]) | Should -Be 'WEBP'
    }
}

Describe 'Get-ConvertibleImages' {
    It 'lists png, jpg and jpeg with relative / paths and skips .obsidian and .trash' {
        $pub = Join-Path $TestDrive 'convertible'
        foreach ($rel in 'img/a.png', 'img/b.JPG', 'c.jpeg', 'img/d.webp', 'img/e.gif', 'img/f.svg', '.obsidian/x.png', '.trash/y.jpg') {
            New-TestFile $pub $rel | Out-Null
        }
        @(Get-ConvertibleImages -PublishDir $pub) | Should -Be @('c.jpeg', 'img/a.png', 'img/b.JPG')
    }
}

Describe 'Build-PublishStaging' {
    BeforeAll {
        $script:filters = @('/XD', '.obsidian', '.trash', '/XF', 'index.md', 'desktop.ini', 'Thumbs.db')
        function New-StagingCase {
            param([string]$Name)
            $root = Join-Path $TestDrive $Name
            [pscustomobject]@{
                Pub     = Join-Path $root 'Publish'
                Staging = Join-Path $root 'staging'
                Content = Join-Path $root 'content'
            }
        }
        function Get-Sha256 { param([string]$Path) (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
    }

    BeforeEach {
        Mock Convert-ImageToWebp { [IO.File]::WriteAllText($Destination, 'webp') }
    }

    It 'converts png and jpg to webp in staging, removes the originals and rewrites the notes' {
        $c = New-StagingCase 'convert'
        New-TestFile $c.Pub 'img/a.png' 'PNG' | Out-Null
        New-TestFile $c.Pub 'img/b.jpg' 'JPG' | Out-Null
        New-TestFile $c.Pub 'n.md' "---`ntitle: T`nimage: img/a.png`n---`n![x](img/b.jpg)`n![[a.png|300]]`n" | Out-Null

        $r = Build-PublishStaging -PublishDir $c.Pub -StagingDir $c.Staging -ContentDir $c.Content -Manifest @{} -RobocopyFilters $script:filters

        @($r.Converted).Count | Should -Be 2
        Join-Path $c.Staging 'img/a.webp' | Should -Exist
        Join-Path $c.Staging 'img/b.webp' | Should -Exist
        Join-Path $c.Staging 'img/a.png' | Should -Not -Exist
        Join-Path $c.Staging 'img/b.jpg' | Should -Not -Exist
        [IO.File]::ReadAllText((Join-Path $c.Staging 'n.md')) |
            Should -BeExactly "---`ntitle: T`nimage: img/a.webp`n---`n![x](img/b.webp)`n![[a.webp|300]]`n"
        $r.Manifest['img/a.webp'].sha256 | Should -Be (Get-Sha256 (Join-Path $c.Pub 'img/a.png'))
        $r.Manifest['img/a.webp'].params | Should -Be 'webp-lossless-1600'
        $r.Manifest['img/b.webp'].params | Should -Be 'webp-q80-1600'
    }

    It 'passes webp, gif and svg through untouched and never calls the converter' {
        $c = New-StagingCase 'passthrough'
        New-TestFile $c.Pub 'img/x.webp' | Out-Null
        New-TestFile $c.Pub 'img/g.gif' | Out-Null
        New-TestFile $c.Pub 'img/s.svg' | Out-Null
        $note = "---`ntitle: Known and unknown threats to Bitcoin`n---`n![alt](img/x.webp)`n![g](img/g.gif)`n![[s.svg]]`n"
        New-TestFile $c.Pub 'Known and unknown threats to Bitcoin.md' $note | Out-Null

        $r = Build-PublishStaging -PublishDir $c.Pub -StagingDir $c.Staging -ContentDir $c.Content -Manifest @{} -RobocopyFilters $script:filters

        Should -Invoke Convert-ImageToWebp -Times 0 -Exactly
        [IO.File]::ReadAllText((Join-Path $c.Staging 'Known and unknown threats to Bitcoin.md')) | Should -BeExactly $note
        @($r.Converted).Count | Should -Be 0
        $r.Manifest.Count | Should -Be 0
    }

    It 'reuses the webp from content when hash and params match' {
        $c = New-StagingCase 'reuse'
        $png = New-TestFile $c.Pub 'img/a.png' 'PNG'
        New-TestFile $c.Pub 'n.md' "![[a.png]]`n" | Out-Null
        New-TestFile $c.Content 'img/a.webp' 'cached-bytes' | Out-Null
        $manifest = @{ 'img/a.webp' = @{ sha256 = (Get-Sha256 $png); params = 'webp-lossless-1600' } }

        $r = Build-PublishStaging -PublishDir $c.Pub -StagingDir $c.Staging -ContentDir $c.Content -Manifest $manifest -RobocopyFilters $script:filters

        @($r.Reused) | Should -Be @('img/a.png')
        @($r.Converted).Count | Should -Be 0
        Should -Invoke Convert-ImageToWebp -Times 0 -Exactly
        [IO.File]::ReadAllText((Join-Path $c.Staging 'img/a.webp')) | Should -BeExactly 'cached-bytes'
        [IO.File]::ReadAllText((Join-Path $c.Staging 'n.md')) | Should -BeExactly "![[a.webp]]`n"
    }

    It 'reconverts when the source hash or the params change' -ForEach @(
        @{ Why = 'hash'; Sha = 'deadbeef'; Params = 'webp-lossless-1600' }
        @{ Why = 'params'; Sha = $null; Params = 'webp-q80-1600' }
    ) {
        $c = New-StagingCase "reconvert-$Why"
        $png = New-TestFile $c.Pub 'img/a.png' 'PNG'
        New-TestFile $c.Pub 'n.md' "![[a.png]]`n" | Out-Null
        New-TestFile $c.Content 'img/a.webp' 'cached-bytes' | Out-Null
        $entrySha = if ($Sha) { $Sha } else { Get-Sha256 $png }
        $manifest = @{ 'img/a.webp' = @{ sha256 = $entrySha; params = $Params } }

        $r = Build-PublishStaging -PublishDir $c.Pub -StagingDir $c.Staging -ContentDir $c.Content -Manifest $manifest -RobocopyFilters $script:filters

        Should -Invoke Convert-ImageToWebp -Times 1 -Exactly
        @($r.Converted) | Should -Be @('img/a.png')
        @($r.Reused).Count | Should -Be 0
        [IO.File]::ReadAllText((Join-Path $c.Staging 'img/a.webp')) | Should -BeExactly 'webp'
        $r.Manifest['img/a.webp'].sha256 | Should -Be (Get-Sha256 $png)
        $r.Manifest['img/a.webp'].params | Should -Be 'webp-lossless-1600'
    }

    It 'drops manifest entries of images no longer published' {
        $c = New-StagingCase 'orphan'
        New-TestFile $c.Pub 'img/a.png' | Out-Null
        New-TestFile $c.Pub 'n.md' "![[a.png]]`n" | Out-Null
        $manifest = @{ 'img/gone.webp' = @{ sha256 = 'aa'; params = 'webp-q80-1600' } }

        $r = Build-PublishStaging -PublishDir $c.Pub -StagingDir $c.Staging -ContentDir $c.Content -Manifest $manifest -RobocopyFilters $script:filters

        $r.Manifest.ContainsKey('img/gone.webp') | Should -BeFalse
        $r.Manifest.ContainsKey('img/a.webp') | Should -BeTrue
    }

    It 'keeps CRLF, BOM and accented names intact while rewriting' {
        $c = New-StagingCase 'bytes'
        New-TestFile $c.Pub 'Immagini città/Foto Bella.PNG' 'A' | Out-Null
        $crlf = "---`r`ntitle: Città`r`nimage: Immagini città/Foto Bella.PNG`r`n---`r`nè fine`r`n"
        $bom = [byte[]](0xEF, 0xBB, 0xBF) + [Text.Encoding]::UTF8.GetBytes("![[Foto Bella.PNG]]`r`n")
        New-TestFile $c.Pub 'Sezione/Nota è.md' $crlf | Out-Null
        New-Item -ItemType Directory -Force $c.Pub | Out-Null
        [IO.File]::WriteAllBytes((Join-Path $c.Pub 'bom.md'), $bom)

        Build-PublishStaging -PublishDir $c.Pub -StagingDir $c.Staging -ContentDir $c.Content -Manifest @{} -RobocopyFilters $script:filters | Out-Null

        Join-Path $c.Staging 'Immagini città/Foto Bella.webp' | Should -Exist
        [IO.File]::ReadAllText((Join-Path $c.Staging 'Sezione/Nota è.md')) |
            Should -BeExactly ($crlf -replace 'Foto Bella\.PNG', 'Foto Bella.webp')
        $out = [IO.File]::ReadAllBytes((Join-Path $c.Staging 'bom.md'))
        $out[0..2] | Should -Be @(0xEF, 0xBB, 0xBF)
        [Text.Encoding]::UTF8.GetString($out[3..($out.Length - 1)]) | Should -BeExactly "![[Foto Bella.webp]]`r`n"
    }

    It 'throws when the destination webp already exists in staging' {
        $c = New-StagingCase 'collision'
        New-TestFile $c.Pub 'img/a.png' | Out-Null
        New-TestFile $c.Pub 'img/a.webp' | Out-Null
        New-TestFile $c.Pub 'n.md' 'x' | Out-Null

        { Build-PublishStaging -PublishDir $c.Pub -StagingDir $c.Staging -ContentDir $c.Content -Manifest @{} -RobocopyFilters $script:filters } |
            Should -Throw "*Esiste gia'*"
    }

    It 'never modifies the Publish folder' {
        $c = New-StagingCase 'readonly'
        New-TestFile $c.Pub 'img/a.png' 'A' | Out-Null
        New-TestFile $c.Pub 'n.md' "![[a.png]]`n" | Out-Null
        New-TestFile $c.Pub 'sub/m.md' "![](../img/a.png)`n" | Out-Null
        $snapshot = {
            Get-ChildItem -LiteralPath $c.Pub -Recurse -File | Sort-Object FullName |
                ForEach-Object { "$($_.FullName)=$(Get-Sha256 $_.FullName)" }
        }
        $before = @(& $snapshot)

        Build-PublishStaging -PublishDir $c.Pub -StagingDir $c.Staging -ContentDir $c.Content -Manifest @{} -RobocopyFilters $script:filters | Out-Null

        @(& $snapshot) | Should -Be $before
    }
}

Describe 'Get-UnconvertedImageReferences' {
    BeforeEach {
        $script:pub = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        New-TestFile $script:pub 'img/a.png' | Out-Null
        New-TestFile $script:pub 'img/my pic.jpg' | Out-Null
    }

    It 'returns nothing when there are no convertible images' {
        $pub = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        New-TestFile $pub 'n.md' "<img src=`"img/a.png`">" | Out-Null
        @(Get-UnconvertedImageReferences -PublishDir $pub) | Should -HaveCount 0
    }

    It 'reports no false positive for references the rewrite handles, and for code' {
        $fence = '```'
        $body = @(
            '---', 'title: T', 'image: img/a.png', '---',
            '![[a.png]]', '![](img/a.png)', '![a](<img/my pic.jpg>)', '![x](img/my%20pic.jpg "t")',
            '| ![[a.png\|300]] | x |', '![[a.png|300]]', '![[a.png#h]]',
            "${fence}html", '<img src="img/a.png">', $fence, 'Inline `<img src="img/a.png">` ok.'
        ) -join "`n"
        New-TestFile $script:pub 'n.md' $body | Out-Null
        @(Get-UnconvertedImageReferences -PublishDir $script:pub) | Should -HaveCount 0
    }

    It 'reports an img tag, a link with ? or #, and a link without !' -ForEach @(
        @{ Body = '<img src="img/a.png">'; Leaf = 'a.png' }
        @{ Body = '![x](img/a.png?raw=1)'; Leaf = 'a.png' }
        @{ Body = '![x](img/a.png#frag)'; Leaf = 'a.png' }
        @{ Body = '[x](img/a.png)'; Leaf = 'a.png' }
        @{ Body = '<img src="img/my%20pic.jpg">'; Leaf = 'my pic.jpg' }
    ) {
        New-TestFile $script:pub 'n.md' "---`ntitle: T`n---`n$Body`n" | Out-Null
        $r = @(Get-UnconvertedImageReferences -PublishDir $script:pub)
        $r | Should -HaveCount 1
        $r[0] | Should -BeLike "n.md: riferimento a '$Leaf' in una forma che non diventa WebP*"
    }

    It 'does not match a longer file name' {
        New-TestFile $script:pub 'n.md' 'See data.png and a.png.bak' | Out-Null
        @(Get-UnconvertedImageReferences -PublishDir $script:pub) | Should -HaveCount 0
    }
}
