BeforeAll {
    . (Join-Path $PSScriptRoot '..' 'scripts' 'Publish.Validation.ps1')

    function New-TestFile {
        param([string]$Root, [string]$Rel, [string]$Text = 'x')
        $p = Join-Path $Root $Rel
        New-Item -ItemType Directory -Force (Split-Path $p) | Out-Null
        [IO.File]::WriteAllText($p, $Text)
        $p
    }
    function New-TestNote {
        param([string]$Root, [string]$Rel, [string[]]$Front, [string]$Body = 'Corpo.', [string]$Eol = "`n")
        $text = '---' + $Eol + (($Front -join $Eol)) + $Eol + '---' + $Eol + $Body + $Eol
        if ($Front.Count -eq 0) { $text = $Body + $Eol }
        New-TestFile $Root $Rel $text | Out-Null
    }
    function New-ValidFront {
        param([string]$Image = 'img/c.jpg')
        @('title: T', 'description: D', "image: $Image", 'date: 2026-01-01')
    }
}

Describe 'Read-NoteFrontmatter' {
    It 'reads a CRLF file with quoted value containing a colon' {
        $dir = Join-Path $TestDrive 'fm1'
        New-TestNote $dir 'a.md' @('title: "Nota: la prova"', "description: 'Riga'", 'pinned: true') -Eol "`r`n"
        $fm = Read-NoteFrontmatter -Path (Join-Path $dir 'a.md')
        $fm['title'] | Should -Be 'Nota: la prova'
        $fm['description'] | Should -Be 'Riga'
        $fm['pinned'] | Should -Be 'true'
    }
    It 'returns an empty hashtable without frontmatter' {
        $dir = Join-Path $TestDrive 'fm2'
        New-TestNote $dir 'a.md' @()
        (Read-NoteFrontmatter -Path (Join-Path $dir 'a.md')).Count | Should -Be 0
    }
}

Describe 'Test-PublishNotes' {
    BeforeEach {
        $script:pub = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        New-TestFile $pub 'img/c.jpg' | Out-Null
    }

    It 'errors on an unquoted value with ": " that breaks the Quartz build' {
        New-TestNote $pub 'a.md' @('title: T', 'description: Rust: what was easy', 'image: img/c.jpg', 'date: 2026-01-01')
        New-TestNote $pub 'b.md' @('title: Ends with a colon:', 'description: D', 'image: img/c.jpg', 'date: 2026-01-01')
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -HaveCount 2
        $r.Errors[0] | Should -Match "a\.md: campo 'description'.*virgolette"
        $r.Errors[1] | Should -Match "b\.md: campo 'title'.*virgolette"
    }

    It 'accepts quoted values, inline lists and colons without a space' {
        New-TestNote $pub 'a.md' @('title: "Rust: what was easy"', "description: 'Signing offline: sync later'", 'image: img/c.jpg', 'date: 2026-01-01', 'tags: [mesh, rust]')
        New-TestNote $pub 'b.md' @('title: Ratio 3:1 at 10:30', 'description: See https://example.org/a', 'image: img/c.jpg', 'date: 2026-01-01')
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -BeNullOrEmpty
    }

    It 'accepts tags as a YAML list or inline, without errors or warnings' {
        New-TestNote $pub 'a.md' ((New-ValidFront) + @('tags:', '  - mesh', '  - Smart Contracts'))
        New-TestNote $pub 'b.md' ((New-ValidFront) + @('tags: [mesh, rust]'))
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -BeNullOrEmpty
        $r.Warnings | Should -BeNullOrEmpty
        $r.Notes.Count | Should -Be 2
    }

    It 'accepts a valid note' {
        New-TestNote $pub 'a.md' (New-ValidFront)
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -BeNullOrEmpty
        $r.Warnings | Should -BeNullOrEmpty
        $r.Notes.Count | Should -Be 1
        $r.Notes[0].Title | Should -Be 'T'
        $r.Notes[0].Pinned | Should -BeFalse
    }

    It 'reports a missing <field>' -ForEach @(
        @{ field = 'title' }, @{ field = 'description' }, @{ field = 'image' }
    ) {
        $front = (New-ValidFront) | Where-Object { $_ -notlike "$field*" }
        New-TestNote $pub 'a.md' $front
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors.Count | Should -Be 1
        $r.Errors[0] | Should -BeLike "a.md: *$field*"
    }

    It 'errors on a missing image file' {
        New-TestNote $pub 'a.md' (New-ValidFront -Image 'img/nope.jpg')
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeLike '*a.md: *nope.jpg*'
    }

    It 'accepts an image with spaces and accents' {
        New-TestFile $pub 'img/città 1.jpg' | Out-Null
        New-TestNote $pub 'a.md' (New-ValidFront -Image 'img/città 1.jpg')
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeNullOrEmpty
    }

    It 'resolves image relative to the Publish root for a note in a subfolder' {
        New-TestNote $pub 'sub/a.md' (New-ValidFront)
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeNullOrEmpty
    }

    It 'allows 4 pinned notes' {
        1..4 | ForEach-Object { New-TestNote $pub "n$_.md" ((New-ValidFront) + 'pinned: true') }
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeNullOrEmpty
    }

    It 'errors with all names when 5 notes are pinned' {
        1..5 | ForEach-Object { New-TestNote $pub "n$_.md" ((New-ValidFront) + 'pinned: true') }
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors.Count | Should -Be 1
        1..5 | ForEach-Object { $r.Errors[0] | Should -BeLike "*n$_.md*" }
    }

    It 'warns (not errors) on a missing date' {
        New-TestNote $pub 'a.md' ((New-ValidFront) | Where-Object { $_ -notlike 'date*' })
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -BeNullOrEmpty
        $r.Warnings | Should -BeLike 'a.md: *date*'
    }

    It 'warns on an unparsable date' {
        New-TestNote $pub 'a.md' (((New-ValidFront) | Where-Object { $_ -notlike 'date*' }) + 'date: 31/12/2026')
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -BeNullOrEmpty
        $r.Warnings | Should -BeLike 'a.md: *date*'
    }

    It 'warns on a wikilink to a note that is not published' {
        New-TestNote $pub 'a.md' (New-ValidFront) -Body 'Vedi [[altra-nota]].'
        (Test-PublishNotes -PublishDir $pub).Warnings | Should -BeLike 'a.md: *altra-nota*'
    }

    It 'does not warn on valid links, aliases, headings or embeds' {
        New-TestNote $pub 'a.md' (New-ValidFront) -Body 'Vedi [[b]], [[b|alias]], [[b#Sezione]] e ![[c.jpg]].'
        New-TestNote $pub 'b.md' (New-ValidFront)
        (Test-PublishNotes -PublishDir $pub).Warnings | Should -BeNullOrEmpty
    }

    It 'errors on a body embed whose file is missing' {
        New-TestNote $pub 'a.md' (New-ValidFront) -Body "![[nope.png]]`n![a](img/nope.webp)"
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -HaveCount 2
        $r.Errors[0] | Should -BeLike '*immagine nel corpo non trovata*nope.png*'
        $r.Errors[1] | Should -BeLike '*immagine nel corpo non trovata*img/nope.webp*'
    }

    It 'accepts body embeds that exist, with encoded spaces, angle brackets, size and anchor' {
        New-TestFile $pub 'img/città 1.jpg' | Out-Null
        $body = "![x](img/citt%C3%A0%201.jpg)`n![x](<img/città 1.jpg>)`n![[città 1.jpg|400]]`n![[c.jpg#a]]"
        New-TestNote $pub 'a.md' (New-ValidFront) -Body $body
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeNullOrEmpty
    }

    It 'resolves a bare wikilink name anywhere in Publish and a markdown path relative to the note' {
        New-TestFile $pub 'img/x.png' | Out-Null
        New-TestNote $pub 'sub/n.md' (New-ValidFront) -Body "![[x.png]]`n![a](../img/x.png)"
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeNullOrEmpty
    }

    It 'ignores embeds inside fenced and inline code' {
        $fence = '```'
        $body = "${fence}`n![[nope.png]]`n![a](nope2.png)`n${fence}`nInline ``![[nope.png]]`` resta ignorato."
        New-TestNote $pub 'a.md' (New-ValidFront) -Body $body
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeNullOrEmpty
    }

    It 'does not let a stray inline fence in prose mask later embeds' {
        $fence = '```'
        New-TestNote $pub 'a.md' (New-ValidFront) -Body "Use $fence inline`n![[missing.png]]"
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeLike '*immagine nel corpo non trovata*missing.png*'
    }

    It 'still masks tilde fences and fences indented up to 3 spaces' {
        $fence = '```'
        $body = "~~~`n![[nope.png]]`n~~~`n   ${fence}md`n![[nope2.png]]`n   ${fence}"
        New-TestNote $pub 'a.md' (New-ValidFront) -Body $body
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeNullOrEmpty
    }

    It 'resolves the table form of an aliased embed (\|)' {
        New-TestFile $pub 'img/x.png' | Out-Null
        New-TestNote $pub 'a.md' (New-ValidFront) -Body '| ![[x.png\|300]] | ![[nope.png\|300]] |'
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -HaveCount 1
        $r.Errors[0] | Should -BeLike '*nope.png*'
        $r.Errors[0] | Should -Not -BeLike '*\*'
    }

    It 'finds a shortest-path markdown link by file name anywhere in Publish' {
        New-TestFile $pub 'img/Pasted image x.png' | Out-Null
        New-TestNote $pub 'sub/n.md' (New-ValidFront) -Body "![](Pasted%20image%20x.png)`n![](Pasted%20image%20y.png)"
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -HaveCount 1
        $r.Errors[0] | Should -BeLike '*Pasted image y.png*'
    }

    It 'ignores remote images' {
        New-TestNote $pub 'a.md' (New-ValidFront) -Body "![x](https://example.com/a.png)`n![x](data:image/png;base64,AAAA)"
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeNullOrEmpty
    }

    It 'treats uppercase extensions as images' {
        New-TestNote $pub 'a.md' (New-ValidFront) -Body '![[X.PNG]]'
        (Test-PublishNotes -PublishDir $pub).Errors | Should -BeLike '*X.PNG*'
    }

    It 'errors when two sources would become the same webp' {
        'img/a.png', 'img/a.webp', 'img/b.png', 'img/b.jpg' | ForEach-Object { New-TestFile $pub $_ | Out-Null }
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -HaveCount 2
        $r.Errors | ForEach-Object { $_ | Should -BeLike 'collisione:*' }
        $r.Errors[0] | Should -BeLike '*a.png*a.webp*'
        $r.Errors[1] | Should -BeLike '*b.jpg*b.png*'
    }

    It 'reports the three required fields for a note without frontmatter' {
        New-TestNote $pub 'a.md' @()
        (Test-PublishNotes -PublishDir $pub).Errors.Count | Should -Be 3
    }

    It 'ignores .obsidian and .trash' {
        New-TestNote $pub '.obsidian/x.md' @()
        New-TestNote $pub '.trash/y.md' @()
        $r = Test-PublishNotes -PublishDir $pub
        $r.Errors | Should -BeNullOrEmpty
        $r.Notes.Count | Should -Be 0
    }
}
