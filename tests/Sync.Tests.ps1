BeforeAll {
    . (Join-Path $PSScriptRoot '..' 'scripts' 'Publish.Validation.ps1')
    . (Join-Path $PSScriptRoot '..' 'scripts' 'Publish.Images.ps1')
    . (Join-Path $PSScriptRoot '..' 'scripts' 'Publish.Sync.ps1')

    function Invoke-Git { param([string]$Dir) & git -C $Dir @args 2>&1 | Out-Null; if ($LASTEXITCODE -ne 0) { throw "git $args failed in $Dir" } }
    function Get-Git { param([string]$Dir) (& git -C $Dir @args 2>&1) -join "`n" }

    function New-Env {
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $e = @{ Root = $root; Remote = Join-Path $root 'remote.git'; Repo = Join-Path $root 'repo'; Pub = Join-Path $root 'Publish' }
        New-Item -ItemType Directory -Force $e.Remote, $e.Repo, (Join-Path $e.Repo 'content'), (Join-Path $e.Pub 'img') | Out-Null
        & git init --bare -b main $e.Remote 2>&1 | Out-Null
        & git init -b main $e.Repo 2>&1 | Out-Null
        Invoke-Git $e.Repo config user.name tester
        Invoke-Git $e.Repo config user.email t@example.com
        Invoke-Git $e.Repo config core.autocrlf false
        Set-Content (Join-Path $e.Repo 'content/index.md') "---`ntitle: Home`n---`n"
        Invoke-Git $e.Repo add -A
        Invoke-Git $e.Repo commit -m init
        Invoke-Git $e.Repo remote add origin $e.Remote
        Invoke-Git $e.Repo push -u origin main
        [IO.File]::WriteAllText((Join-Path $e.Pub 'img/c.jpg'), 'jpg')
        $e
    }
    function Add-Note {
        param($e, [string]$Rel, [string[]]$Extra = @(), [string]$Image = 'img/c.jpg')
        $text = (@('---', 'title: T', 'description: D', "image: $Image", 'date: 2026-01-01') + $Extra + @('---', 'Corpo.')) -join "`n"
        $p = Join-Path $e.Pub $Rel
        New-Item -ItemType Directory -Force (Split-Path $p) | Out-Null
        [IO.File]::WriteAllText($p, $text)
    }
    function Invoke-PublishCapture {
        param([hashtable]$Params)
        $r = Invoke-Publish @Params 6>&1
        [pscustomobject]@{
            Code = ($r | Where-Object { $_ -is [int] } | Select-Object -Last 1)
            Text = (($r | Where-Object { $_ -is [System.Management.Automation.InformationRecord] }) -join "`n")
        }
    }
    function Get-Commits { param($e) [int](Get-Git $e.Repo rev-list --count HEAD) }
}

Describe 'Invoke-Publish' {
    BeforeEach {
        # Add-Note uses the cover img/c.jpg, which is now converted: no real magick in these tests.
        Mock Test-ImageToolAvailable { $true }
        Mock Convert-ImageToWebp { [IO.File]::WriteAllText($Destination, 'webp') }
    }

    It 'publishes a valid note: mirror, commit message, push' {
        $e = New-Env
        Add-Note $e 'a.md'
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 0
        Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeTrue
        Test-Path (Join-Path $e.Repo 'content/img/c.webp') | Should -BeTrue
        Test-Path (Join-Path $e.Repo 'content/img/c.jpg') | Should -BeFalse
        (Get-Git $e.Repo log -1 --format=%s) | Should -Be 'publish: 1 aggiornate, 0 rimosse'
        (Get-Git $e.Remote log -1 --format=%s main) | Should -Be 'publish: 1 aggiornate, 0 rimosse'
        $r.Text | Should -BeLike '*content/a.md*'
    }

    It 'keeps the repo-owned content/index.md' {
        $e = New-Env
        Add-Note $e 'a.md'
        Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo } | Out-Null
        Test-Path (Join-Path $e.Repo 'content/index.md') | Should -BeTrue
    }

    It 'does not commit when nothing changed' {
        $e = New-Env
        Add-Note $e 'a.md'
        Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo } | Out-Null
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 0
        Get-Commits $e | Should -Be $before
    }

    It 'removes a deleted note from content' {
        $e = New-Env
        Add-Note $e 'a.md'; Add-Note $e 'b.md'
        Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo } | Out-Null
        Remove-Item (Join-Path $e.Pub 'b.md')
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 0
        Test-Path (Join-Path $e.Repo 'content/b.md') | Should -BeFalse
        (Get-Git $e.Repo log -1 --format=%s) | Should -Be 'publish: 0 aggiornate, 1 rimosse'
    }

    It 'stops with code 1 and changes nothing when validation fails' {
        $e = New-Env
        Add-Note $e 'a.md'
        [IO.File]::WriteAllText((Join-Path $e.Pub 'bad.md'), "---`ntitle: X`n---`n")
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 1
        $r.Text | Should -BeLike '*bad.md*'
        Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeFalse
        Get-Commits $e | Should -Be $before
    }

    It 'refuses a missing or empty Publish folder and leaves content intact' {
        $e = New-Env
        Add-Note $e 'a.md'
        Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo } | Out-Null
        $empty = Join-Path $e.Root 'Vuota'
        New-Item -ItemType Directory $empty | Out-Null
        foreach ($dir in @($empty, (Join-Path $e.Root 'NonEsiste'))) {
            $r = Invoke-PublishCapture @{ PublishDir = $dir; RepoDir = $e.Repo }
            $r.Code | Should -Not -Be 0
            Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeTrue
        }
    }

    It 'does not copy .obsidian into content' {
        $e = New-Env
        Add-Note $e 'a.md'
        New-Item -ItemType Directory (Join-Path $e.Pub '.obsidian') | Out-Null
        Set-Content (Join-Path $e.Pub '.obsidian/x.md') 'x'
        Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo } | Out-Null
        Test-Path (Join-Path $e.Repo 'content/.obsidian') | Should -BeFalse
    }

    It '-WhatIf lists planned changes and touches nothing' {
        $e = New-Env
        Add-Note $e 'a.md'
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo; WhatIf = $true }
        $r.Code | Should -Be 0
        $r.Text | Should -BeLike '*a.md*'
        Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeFalse
        Get-Commits $e | Should -Be $before
    }

    It 'returns code 2 and keeps the local commit when push fails' {
        $e = New-Env
        Add-Note $e 'a.md'
        Invoke-Git $e.Repo remote set-url --push origin (Join-Path $e.Root 'nope.git')
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 2
        Get-Commits $e | Should -Be ($before + 1)
        $r.Text | Should -BeLike '*rilanci*'
    }

    It 're-running after a failed push pushes the stranded commit' {
        $e = New-Env
        Add-Note $e 'a.md'
        Invoke-Git $e.Repo remote set-url --push origin (Join-Path $e.Root 'nope.git')
        (Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }).Code | Should -Be 2
        Invoke-Git $e.Repo remote set-url --push origin $e.Remote
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 0
        (Get-Git $e.Remote log -1 --format=%s main) | Should -Be 'publish: 1 aggiornate, 0 rimosse'
    }

    It 'refuses to publish from a branch other than main and changes nothing' {
        $e = New-Env
        Add-Note $e 'a.md'
        Invoke-Git $e.Repo checkout -b feature
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 2
        $r.Text | Should -BeLike '*main*'
        Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeFalse
        Get-Commits $e | Should -Be $before
    }

    It 'publishes converted images: webp in content, notes reference webp, manifest in the same commit' {
        $e = New-Env
        Add-Note $e 'a.md'
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 0
        Test-Path (Join-Path $e.Repo 'content/img/c.webp') | Should -BeTrue
        (Get-Content (Join-Path $e.Repo 'content/a.md') -Raw) | Should -BeLike '*img/c.webp*'
        (Get-Git $e.Repo show HEAD:scripts/image-manifest.json) | Should -BeLike '*img/c.webp*'
    }

    It 'stops with code 1 and changes nothing when magick is missing and images need converting' {
        $e = New-Env
        Add-Note $e 'a.md'
        Mock Test-ImageToolAvailable { $false }
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 1
        $r.Text | Should -BeLike '*winget install ImageMagick.ImageMagick*'
        Get-Commits $e | Should -Be $before
        Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeFalse
    }

    It 'publishes without magick when nothing needs converting' {
        $e = New-Env
        Remove-Item (Join-Path $e.Pub 'img/c.jpg')
        [IO.File]::WriteAllText((Join-Path $e.Pub 'img/c.webp'), 'webp')
        Add-Note $e 'a.md' -Image 'img/c.webp'
        Mock Test-ImageToolAvailable { $false }
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 0
        Test-Path (Join-Path $e.Repo 'content/img/c.webp') | Should -BeTrue
    }

    It 'pulls remote changes before mirroring' {
        $e = New-Env
        Add-Note $e 'a.md'
        $other = Join-Path $e.Root 'other'
        & git clone $e.Remote $other 2>&1 | Out-Null
        Invoke-Git $other config user.name other
        Invoke-Git $other config user.email o@example.com
        Set-Content (Join-Path $other 'notes.txt') 'remote change'
        Invoke-Git $other add -A
        Invoke-Git $other commit -m 'remote commit'
        Invoke-Git $other push origin main
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 0
        $subjects = (Get-Git $e.Remote log --format=%s main) -split "`n"
        $subjects | Should -Contain 'remote commit'
        $subjects | Should -Contain 'publish: 1 aggiornate, 0 rimosse'
    }

    It 'returns code 2 and changes nothing when git pull fails' {
        $e = New-Env
        Add-Note $e 'a.md'
        Invoke-Git $e.Repo remote set-url origin (Join-Path $e.Root 'nope.git')
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 2
        $r.Text | Should -BeLike '*pull*'
        Get-Commits $e | Should -Be $before
        Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeFalse
    }

    It 'returns code 2 and shows git output when untracked files would be overwritten' {
        $e = New-Env
        Add-Note $e 'a.md'
        $other = Join-Path $e.Root 'other'
        & git clone $e.Remote $other 2>&1 | Out-Null
        Invoke-Git $other config user.name other
        Invoke-Git $other config user.email o@example.com
        Set-Content (Join-Path $other 'notes.txt') 'remote notes'
        Invoke-Git $other add -A
        Invoke-Git $other commit -m 'remote notes'
        Invoke-Git $other push origin main
        Set-Content (Join-Path $e.Repo 'notes.txt') 'local notes'
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 2
        $r.Text | Should -BeLike '*notes.txt*'
        Get-Commits $e | Should -Be $before
    }

    It '-WhatIf lists images to convert and never calls the converter' {
        $e = New-Env
        Add-Note $e 'a.md'
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo; WhatIf = $true }
        $r.Code | Should -Be 0
        $r.Text | Should -BeLike '*Immagini pubblicate come WebP*'
        $r.Text | Should -BeLike '*img/c.jpg*'
        Should -Invoke Convert-ImageToWebp -Times 0
        Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeFalse
        Test-Path (Join-Path $e.Repo 'content/img') | Should -BeFalse
    }

    It 'returns code 2 and leaves no rebase in progress when the pull conflicts' {
        $e = New-Env
        Add-Note $e 'a.md'
        (Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }).Code | Should -Be 0
        # Stranded local publish commit that edits content/a.md.
        Add-Note $e 'a.md' -Extra @('tags: local')
        Invoke-Git $e.Repo remote set-url --push origin (Join-Path $e.Root 'nope.git')
        (Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }).Code | Should -Be 2
        # A second clone pushes a conflicting edit of the same lines.
        $other = Join-Path $e.Root 'other'
        & git clone $e.Remote $other 2>&1 | Out-Null
        Invoke-Git $other config user.name other
        Invoke-Git $other config user.email o@example.com
        $remoteText = (Get-Content (Join-Path $other 'content/a.md') -Raw) -replace 'date: 2026-01-01', "date: 2026-01-01`ntags: remote"
        [IO.File]::WriteAllText((Join-Path $other 'content/a.md'), $remoteText)
        Invoke-Git $other add -A
        Invoke-Git $other commit -m 'remote edit a'
        Invoke-Git $other push origin main
        Invoke-Git $e.Repo remote set-url --push origin $e.Remote
        $headBefore = Get-Git $e.Repo rev-parse HEAD
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 2
        Test-Path (Join-Path $e.Repo '.git/rebase-merge') | Should -BeFalse
        Test-Path (Join-Path $e.Repo '.git/rebase-apply') | Should -BeFalse
        Get-Git $e.Repo rev-parse HEAD | Should -Be $headBefore
        $r.Text | Should -BeLike '*Rebase annullato*'
    }

    It 'stashes local changes in content/ and still pulls and publishes' {
        $e = New-Env
        Add-Note $e 'a.md'
        $other = Join-Path $e.Root 'other'
        & git clone $e.Remote $other 2>&1 | Out-Null
        Invoke-Git $other config user.name other
        Invoke-Git $other config user.email o@example.com
        Set-Content (Join-Path $other 'notes.txt') 'remote change'
        Invoke-Git $other add -A
        Invoke-Git $other commit -m 'remote commit'
        Invoke-Git $other push origin main
        Add-Content (Join-Path $e.Repo 'content/index.md') 'edited by hand'
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 0
        @((Get-Git $e.Repo stash list) -split "`n" | Where-Object { $_ }) | Should -HaveCount 1
        $r.Text | Should -BeLike '*git stash*'
        (Get-Git $e.Remote log --format=%s main) -split "`n" | Should -Contain 'remote commit'
    }

    It 'stops with code 2 and restores the stash when a change outside content/ blocks the pull' {
        $e = New-Env
        Set-Content (Join-Path $e.Repo 'notes.txt') 'v1'
        Invoke-Git $e.Repo add -A
        Invoke-Git $e.Repo commit -m 'add notes'
        Invoke-Git $e.Repo push origin main
        Add-Note $e 'a.md'
        $other = Join-Path $e.Root 'other'
        & git clone $e.Remote $other 2>&1 | Out-Null
        Invoke-Git $other config user.name other
        Invoke-Git $other config user.email o@example.com
        Set-Content (Join-Path $other 'notes.txt') 'remote v2'
        Invoke-Git $other add -A
        Invoke-Git $other commit -m 'remote notes'
        Invoke-Git $other push origin main
        Set-Content (Join-Path $e.Repo 'notes.txt') 'local v1 edited'
        Add-Content (Join-Path $e.Repo 'content/index.md') 'edited by hand'
        $statusBefore = Get-Git $e.Repo status --porcelain
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 2
        Get-Git $e.Repo status --porcelain | Should -Be $statusBefore
        @((Get-Git $e.Repo stash list) -split "`n" | Where-Object { $_ }) | Should -HaveCount 0
    }

    It 'refuses an img tag reference to a converted image: code 1, error names the file, nothing written' {
        $e = New-Env
        Add-Note $e 'a.md' -Extra @('tags: x')
        Add-Content (Join-Path $e.Pub 'a.md') '<img src="img/c.jpg">'
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 1
        $r.Text | Should -BeLike '*c.jpg*'
        $r.Text | Should -BeLike '*Pubblicazione annullata*'
        Test-Path (Join-Path $e.Repo 'content/a.md') | Should -BeFalse
        Get-Commits $e | Should -Be $before
    }

    It 'reports the same error in -WhatIf, before the magick check' {
        $e = New-Env
        Add-Note $e 'a.md'
        Add-Content (Join-Path $e.Pub 'a.md') '<img src="img/c.jpg">'
        Mock Test-ImageToolAvailable { $false }
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo; WhatIf = $true }
        $r.Code | Should -Be 1
        $r.Text | Should -BeLike '*c.jpg*'
        $r.Text | Should -Not -BeLike '*winget*'
    }

    It '-WhatIf after a publish does not list converted images as new or extra' {
        $e = New-Env
        Add-Note $e 'a.md'
        (Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }).Code | Should -Be 0
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo; WhatIf = $true }
        $r.Code | Should -Be 0
        $r.Text | Should -Not -BeLike '*EXTRA*'
        $r.Text | Should -Not -BeLike '*New File*c.jpg*'
        $r.Text | Should -BeLike '*img/c.jpg*'
    }

    It 'does not call the converter on a second run over an unchanged repo' {
        $e = New-Env
        Add-Note $e 'a.md'
        (Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }).Code | Should -Be 0
        Should -Invoke Convert-ImageToWebp -Times 1 -Exactly
        # The count is cumulative: still 1 after the second run means no further conversion happened.
        (Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }).Code | Should -Be 0
        Should -Invoke Convert-ImageToWebp -Times 1 -Exactly
    }

    It 'returns code 2 with the error message and no commit when the converter throws' {
        $e = New-Env
        Add-Note $e 'a.md'
        Mock Convert-ImageToWebp { throw 'boom' }
        $stagingBefore = @(Get-ChildItem ([IO.Path]::GetTempPath()) -Directory -Filter 'publish-staging-*').Count
        $before = Get-Commits $e
        $r = Invoke-PublishCapture @{ PublishDir = $e.Pub; RepoDir = $e.Repo }
        $r.Code | Should -Be 2
        $r.Text | Should -BeLike '*boom*'
        Get-Commits $e | Should -Be $before
        @(Get-ChildItem (Join-Path $e.Repo 'content') -Recurse -File).Count | Should -Be 1
        @(Get-ChildItem ([IO.Path]::GetTempPath()) -Directory -Filter 'publish-staging-*').Count | Should -Be $stagingBefore
    }
}
