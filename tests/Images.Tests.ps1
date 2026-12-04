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
