param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Request,
    [string]$SessionId = "",
    [int]$TimeoutSeconds = 300,
    [switch]$OpenExports
)

$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false

$stateRoot = "D:\Open_Slides\pptx.mcp\.pptx_mcp_state"
$openclawBin = "/home/openclaw/.npm-global/bin/openclaw"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Utf8NoBom {
    param(
        [string]$Path,
        [string]$Value
    )

    [System.IO.File]::WriteAllText($Path, $Value, $utf8NoBom)
}

function Append-Utf8NoBom {
    param(
        [string]$Path,
        [string]$Value
    )

    [System.IO.File]::AppendAllText($Path, $Value, $utf8NoBom)
}

function Convert-WindowsPathToWsl {
    param(
        [string]$Path
    )

    if (-not $Path) {
        return $Path
    }

    $trimmed = $Path.Trim()
    if ($trimmed -match '^(?<drive>[A-Za-z]):\\(?<rest>.*)$') {
        $drive = $matches['drive'].ToLowerInvariant()
        $rest = $matches['rest'] -replace '\\', '/'
        if ($rest) {
            return "/mnt/$drive/$rest"
        }
        return "/mnt/$drive"
    }

    return $trimmed -replace '\\', '/'
}

function Get-ProjectRoot {
    param(
        [string]$ProjectId
    )

    if (-not $ProjectId) {
        return $null
    }

    return Join-Path $stateRoot $ProjectId
}

function Get-ProjectMemoryPaths {
    param(
        [string]$ProjectId
    )

    $projectRoot = Get-ProjectRoot -ProjectId $ProjectId
    if (-not $projectRoot) {
        return $null
    }

    return [ordered]@{
        ProjectRoot     = $projectRoot
        SourceBundleDir = Join-Path $projectRoot "source_bundle"
        Requirements    = Join-Path $projectRoot "requirements.md"
        FailureLedger   = Join-Path $projectRoot "failure_ledger.md"
        ReviewHistory   = Join-Path $projectRoot "review_history.json"
        RevisionLog     = Join-Path $projectRoot "revision_log.json"
        ExportsDir      = Join-Path $projectRoot "exports"
    }
}

function Ensure-ProjectMemory {
    param(
        [string]$ProjectId,
        [string]$RequestText
    )

    $paths = Get-ProjectMemoryPaths -ProjectId $ProjectId
    if (-not $paths) {
        return $null
    }

    New-Item -ItemType Directory -Path $paths.SourceBundleDir -Force | Out-Null

    $sourceReadme = Join-Path $paths.SourceBundleDir "README.md"
    if (-not (Test-Path $sourceReadme)) {
        @"
# source_bundle

Put durable project inputs here.

Recommended contents:
- source markdown or notes
- existing deck assets
- charts, csv/xlsx, screenshots, and figures
- short style references

When continuing a project, OpenClaw should read this folder before making major edits.
"@
        Write-Utf8NoBom -Path $sourceReadme -Value $content
    }

    if (-not (Test-Path $paths.Requirements)) {
        $content = @"
# requirements

Append user-facing deck requirements here.
"@
        Write-Utf8NoBom -Path $paths.Requirements -Value $content
    }

    if (-not (Test-Path $paths.FailureLedger)) {
        $content = @"
# failure_ledger

Record repeated mistakes here so future repair passes do not repeat them.
"@
        Write-Utf8NoBom -Path $paths.FailureLedger -Value $content
    }

    if (-not (Test-Path $paths.ReviewHistory)) {
        Write-Utf8NoBom -Path $paths.ReviewHistory -Value "[]"
    }

    $timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    Append-Utf8NoBom -Path $paths.Requirements -Value "`n## $timestamp`n- $RequestText`n"

    if (Test-Path $paths.RevisionLog) {
        try {
            $entries = Get-Content -Path $paths.RevisionLog -Raw | ConvertFrom-Json
            $reviewEvents = @($entries | Where-Object {
                $_.event -in @("review_completed", "rereview_completed", "auto_repair_applied", "host_repair_from_review_completed")
            })
            Write-Utf8NoBom -Path $paths.ReviewHistory -Value ($reviewEvents | ConvertTo-Json -Depth 8)
        }
        catch {
            # Keep the previous review history if the revision log is not parseable yet.
        }
    }

    return $paths
}

function Get-SourceBundleFiles {
    param(
        [string]$SourceBundleDir
    )

    if (-not (Test-Path $SourceBundleDir)) {
        return @()
    }

    $allowedExtensions = @(
        ".md", ".markdown", ".txt", ".csv"
    )

    return @(Get-ChildItem -Path $SourceBundleDir -File -Recurse |
        Where-Object {
            $allowedExtensions -contains $_.Extension.ToLowerInvariant()
        } |
        Sort-Object FullName)
}

function Sync-ProjectSourcesFromBundle {
    param(
        [string]$ProjectId
    )

    $paths = Get-ProjectMemoryPaths -ProjectId $ProjectId
    if (-not $paths) {
        return @()
    }

    $sourceFiles = Get-SourceBundleFiles -SourceBundleDir $paths.SourceBundleDir
    $projectJsonPath = Join-Path $paths.ProjectRoot "project.json"
    if (-not (Test-Path $projectJsonPath)) {
        return $sourceFiles
    }

    try {
        $projectJson = Get-Content -Path $projectJsonPath -Raw | ConvertFrom-Json
        $fullNames = @($sourceFiles | ForEach-Object { $_.FullName })
        $projectJson.source_paths = $fullNames
        if (-not $projectJson.notes) {
            $projectJson | Add-Member -NotePropertyName notes -NotePropertyValue ([pscustomobject]@{}) -Force
        }
        $syncNote = [pscustomobject]@{
            synced_at = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
            source_count = $fullNames.Count
        }
        if ($projectJson.notes.PSObject.Properties.Name -contains "source_bundle_sync") {
            $projectJson.notes.source_bundle_sync = $syncNote
        } else {
            $projectJson.notes | Add-Member -NotePropertyName source_bundle_sync -NotePropertyValue $syncNote -Force
        }
        Write-Utf8NoBom -Path $projectJsonPath -Value ($projectJson | ConvertTo-Json -Depth 12)
    }
    catch {
        # Leave the project untouched if the state file cannot be updated.
    }

    return $sourceFiles
}

function Resolve-PptxProjectId {
    param(
        [string]$Text
    )

    $match = [regex]::Match($Text, '(?i)(?<![0-9a-f])([0-9a-f]{8})(?![0-9a-f])')
    if (-not $match.Success) {
        return $null
    }

    $suffix = $match.Groups[1].Value.ToLowerInvariant()
    $candidates = @(
        $suffix,
        "pptx-host-$suffix"
    )

    foreach ($candidateName in $candidates) {
        $candidate = Join-Path $stateRoot $candidateName
        if (Test-Path $candidate) {
            return $candidateName
        }
    }

    $dirs = Get-ChildItem $stateRoot -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq $suffix -or $_.Name -eq "pptx-host-$suffix" }
    if ($dirs.Count -gt 0) {
        return $dirs[0].Name
    }

    return $null
}

function Build-OperatorPrompt {
    param(
        [string]$Text
    )

    $normalized = $Text.Trim()
    $projectId = Resolve-PptxProjectId -Text $normalized
    $continuePattern = '(继续|修缮|修改|润色|优化|重做|修一下|改一下|continue|refine|revise|improve|polish|iterate|fix)'
    $isContinue = $projectId -and [regex]::IsMatch($normalized, $continuePattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)

    if ($isContinue) {
        $memory = Get-ProjectMemoryPaths -ProjectId $projectId
        $currentDeckPath = Join-Path $memory.ExportsDir "$projectId.pptx"
        $currentDeckPathWsl = Convert-WindowsPathToWsl -Path $currentDeckPath
        $sourceBundleWsl = Convert-WindowsPathToWsl -Path $memory.SourceBundleDir
        $requirementsWsl = Convert-WindowsPathToWsl -Path $memory.Requirements
        $failureLedgerWsl = Convert-WindowsPathToWsl -Path $memory.FailureLedger
        $reviewHistoryWsl = Convert-WindowsPathToWsl -Path $memory.ReviewHistory
        return @"
Continue from the existing PPTX host project project_id=$projectId.
Do not create a new project.
The short id in the user request maps to the exact existing project id above. Use that exact full project id in every host-tool call.
Before editing, inspect the current deck and read the persistent project memory files below.
Treat the source bundle files as the canonical project inputs for the next generate/build pass.
If the current deck is only a placeholder, regenerate the structure from the source bundle before finishing.
Use the markdown notes, reference decks, screenshots, and CSV/XLSX files already present in the source bundle; they have been synced into the project state.

Current editable deck:
$currentDeckPathWsl

Persistent project memory:
- source bundle: $sourceBundleWsl
- requirements log: $requirementsWsl
- failure ledger: $failureLedgerWsl
- review history: $reviewHistoryWsl

First inspect the current deck and those project memory files, then carry out this request:
$normalized

Workflow guardrails:
- stay inside the Open_Slides PPTX workflow
- prefer the project memory files and source bundle over ad hoc searching
- if you need design inspiration or improvement directions, use web search deliberately and record what changed in the failure ledger when you fix repeated mistakes
- use pptx_host_* tools, not ad hoc scripts
- keep the deck under the 25-slide hard cap
- run finishing, review, and if issues remain run repair and rereview once

Return only:
- project id
- output paths
- page count
- review summary
- rereview delta
- changed files
"@
    }

    return @"
You are working only inside the Open_Slides PPTX workflow.
Do not read Paper/summary.md.
Use the pptx_host_* tools, not ad hoc scripts.

User request:
$normalized

Workflow guardrails:
- prefer 10 / 15 / 20 slide pacing
- hard cap: 25 slides
- one dominant message per slide
- run finishing, review, and if issues remain run repair and rereview once

Return only:
- project id
- output paths
- page count
- review summary
- rereview delta
- changed files
"@
}

function Resolve-SessionId {
    param(
        [string]$RequestedSessionId,
        [string]$ResolvedProjectId
    )

    if ($RequestedSessionId) {
        return $RequestedSessionId
    }

    if ($ResolvedProjectId) {
        $normalized = $ResolvedProjectId.Replace('pptx-host-', '')
        return "open-slides-$normalized"
    }

    return "open-slides-run-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())"
}

function Normalize-Prompt {
    param(
        [string]$Text
    )

    return ([regex]::Replace($Text, '\s+', ' ')).Trim()
}

function Quote-ForBash {
    param(
        [string]$Text
    )

    $quote = [char]39
    $escapedQuote = $quote + '"' + $quote + '"' + $quote
    $escaped = $Text -replace [regex]::Escape($quote), $escapedQuote
    return $quote + $escaped + $quote
}

function Parse-AgentSummary {
    param(
        [string]$Text
    )

    $summary = [ordered]@{
        ProjectId   = $null
        PptxPath    = $null
        PdfPath     = $null
        PageCount   = $null
        ReviewPath  = $null
        ZoomAudit   = $null
        RawText     = $Text.Trim()
    }

    $projectMatch = [regex]::Match($Text, 'Project ID:\s*(?:\*\*)?(?:`)?([A-Za-z0-9\-]+)(?:`)?')
    if ($projectMatch.Success) {
        $summary.ProjectId = $projectMatch.Groups[1].Value
        $projectRoot = Join-Path $stateRoot $summary.ProjectId
        $renderDir = Join-Path $projectRoot "renders"
        $zoomDir = Join-Path $renderDir "zoom_audit"
        if (Test-Path $renderDir) {
            $summary.ReviewPath = $renderDir
        }
        if (Test-Path $zoomDir) {
            $summary.ZoomAudit = $zoomDir
        }
    }

    $pptxMatch = [regex]::Match($Text, 'PPTX:\s*(?:`)?([A-Za-z]:\\[^`\r\n]+)(?:`)?')
    if ($pptxMatch.Success) {
        $summary.PptxPath = $pptxMatch.Groups[1].Value
    }

    $pdfMatch = [regex]::Match($Text, 'PDF:\s*(?:`)?([A-Za-z]:\\[^`\r\n]+)(?:`)?')
    if ($pdfMatch.Success) {
        $summary.PdfPath = $pdfMatch.Groups[1].Value
    }

    $pageMatch = [regex]::Match($Text, 'Page Count:\s*(\d+)')
    if ($pageMatch.Success) {
        $summary.PageCount = [int]$pageMatch.Groups[1].Value
    }

    return [pscustomobject]$summary
}

$resolvedProjectId = Resolve-PptxProjectId -Text $Request
$memoryPaths = $null
$attachedSourceFiles = @()
if ($resolvedProjectId) {
    $memoryPaths = Ensure-ProjectMemory -ProjectId $resolvedProjectId -RequestText $Request
    $attachedSourceFiles = Sync-ProjectSourcesFromBundle -ProjectId $resolvedProjectId
}
$prompt = Normalize-Prompt -Text (Build-OperatorPrompt -Text $Request)
$effectiveSessionId = Resolve-SessionId -RequestedSessionId $SessionId -ResolvedProjectId $resolvedProjectId

$stdoutPath = Join-Path $env:TEMP "openclaw-pptx-stdout-$([guid]::NewGuid().ToString('N')).txt"
$stderrPath = Join-Path $env:TEMP "openclaw-pptx-stderr-$([guid]::NewGuid().ToString('N')).txt"

try {
    $bashCommand = @(
        (Quote-ForBash $openclawBin),
        "agent",
        "--session-id", (Quote-ForBash $effectiveSessionId),
        "--thinking", "minimal",
        "--timeout", $TimeoutSeconds,
        "--json",
        "--message", (Quote-ForBash $prompt)
    ) -join " "

    $jsonOutput = & wsl -d Ubuntu-24.04 -- bash -lc $bashCommand 2>$stderrPath
    $exitCode = $LASTEXITCODE
    $stderrOutput = Get-Content -Path $stderrPath -Raw -ErrorAction SilentlyContinue

    if ($jsonOutput) {
        $jsonOutput | Set-Content -Path $stdoutPath
    }

    if ($exitCode -ne 0) {
        if ($stderrOutput) {
            throw "OpenClaw agent failed with exit code $($exitCode): $stderrOutput"
        }
        throw "OpenClaw agent failed with exit code $($exitCode)."
    }

    if (-not $jsonOutput) {
        if ($stderrOutput) {
            throw "OpenClaw agent returned no JSON output. Stderr: $stderrOutput"
        }
        throw "OpenClaw agent returned no JSON output."
    }
}
finally {
    Remove-Item -Path $stdoutPath, $stderrPath -ErrorAction SilentlyContinue
}

$response = $jsonOutput | ConvertFrom-Json
$payloadText = $response.result.payloads[0].text
$summary = Parse-AgentSummary -Text $payloadText
if (-not $memoryPaths -and $resolvedProjectId) {
    $memoryPaths = Get-ProjectMemoryPaths -ProjectId $resolvedProjectId
} elseif (-not $memoryPaths -and $summary.ProjectId) {
    $memoryPaths = Get-ProjectMemoryPaths -ProjectId $summary.ProjectId
}

Write-Host ""
Write-Host "OpenClaw PPTX run complete." -ForegroundColor Cyan
Write-Host "Session ID: $effectiveSessionId"
if ($summary.ProjectId) {
    Write-Host "Project ID: $($summary.ProjectId)"
}
if ($summary.PageCount -ne $null) {
    Write-Host "Page Count: $($summary.PageCount)"
}
if ($summary.PptxPath) {
    Write-Host "PPTX: $($summary.PptxPath)"
}
if ($summary.PdfPath) {
    Write-Host "PDF:  $($summary.PdfPath)"
}
if ($summary.ReviewPath) {
    Write-Host "Review Renders: $($summary.ReviewPath)"
}
if ($summary.ZoomAudit) {
    Write-Host "Zoom Audit:     $($summary.ZoomAudit)"
}
if ($memoryPaths) {
    Write-Host "Source Bundle:  $($memoryPaths.SourceBundleDir)"
    Write-Host "Requirements:   $($memoryPaths.Requirements)"
    Write-Host "Failure Ledger: $($memoryPaths.FailureLedger)"
    Write-Host "Review History: $($memoryPaths.ReviewHistory)"
}

Write-Host ""
Write-Host "Agent Summary:" -ForegroundColor Yellow
Write-Host $summary.RawText

if ($OpenExports -and $summary.PptxPath) {
    $exportDir = Split-Path -Parent $summary.PptxPath
    if (Test-Path $exportDir) {
        Start-Process explorer.exe $exportDir | Out-Null
    }
}
