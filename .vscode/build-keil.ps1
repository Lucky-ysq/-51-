param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectDir
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$projectPath = Join-Path (Join-Path $repoRoot $ProjectDir) 'Project.uvproj'
$keilPath = 'F:\keil5C51\UV4\UV4.exe'
$logPath = Join-Path $PSScriptRoot 'build.log'
$objectDir = Join-Path (Join-Path $repoRoot $ProjectDir) 'Objects'
$outputHex = Join-Path $objectDir 'Project.hex'
$htmlLogPath = Join-Path $objectDir 'Project.build_log.htm'
$flashHex = Join-Path $PSScriptRoot 'STC89C52RC.hex'

function Sync-ProjectSources {
    param(
        [string]$ProjectFile,
        [string]$ProjectDirectory
    )

    $sourceFiles = @(Get-ChildItem -LiteralPath $ProjectDirectory -File -Filter '*.c' | Sort-Object Name)
    $bytes = [IO.File]::ReadAllBytes($ProjectFile)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $offset = if ($hasBom) { 3 } else { 0 }
    $encoding = [Text.UTF8Encoding]::new($hasBom)
    $projectText = $encoding.GetString($bytes, $offset, $bytes.Length - $offset)
    $groupPattern = [regex]::new('(?s)(<Group>\s*<GroupName>\s*Source Group 1\s*</GroupName>\s*<Files>)(.*?)(</Files>)')
    $groupMatch = $groupPattern.Match($projectText)
    if (-not $groupMatch.Success) {
        throw "Source Group 1 not found in Keil project: $ProjectFile"
    }

    $existingNames = @([regex]::Matches($groupMatch.Groups[2].Value, '(?s)<FileName>(.*?)</FileName>') | ForEach-Object {
        [Net.WebUtility]::HtmlDecode($_.Groups[1].Value)
    })
    $entries = [Collections.Generic.List[string]]::new()
    foreach ($sourceFile in $sourceFiles) {
        if ($existingNames -contains $sourceFile.Name) {
            continue
        }

        $xmlName = [Security.SecurityElement]::Escape($sourceFile.Name)
        $entries.Add("`r`n            <File>`r`n              <FileName>$xmlName</FileName>`r`n              <FileType>1</FileType>`r`n              <FilePath>.\$xmlName</FilePath>`r`n            </File>")
    }

    if ($entries.Count -gt 0) {
        $replacement = $groupMatch.Groups[1].Value + $groupMatch.Groups[2].Value + ($entries -join '') + $groupMatch.Groups[3].Value
        $updatedProjectText = $projectText.Remove($groupMatch.Index, $groupMatch.Length).Insert($groupMatch.Index, $replacement)
        [IO.File]::WriteAllText($ProjectFile, $updatedProjectText, $encoding)
        Write-Host "Added $($entries.Count) C source file(s) to Source Group 1."
    }
}

if (-not (Test-Path -LiteralPath $keilPath)) {
    throw "Keil executable not found: $keilPath"
}
if (-not (Test-Path -LiteralPath $projectPath)) {
    throw "Keil project not found: $projectPath"
}

Sync-ProjectSources -ProjectFile $projectPath -ProjectDirectory (Split-Path -Parent $projectPath)

Remove-Item -LiteralPath $logPath -Force -ErrorAction SilentlyContinue
$buildStartedUtc = [DateTime]::UtcNow
& $keilPath '-b' $projectPath '-j0' '-o' $logPath
$buildExitCode = $LASTEXITCODE
$buildText = ''

$freshLog = $false
for ($attempt = 0; $attempt -lt 60; $attempt++) {
    foreach ($candidate in @($logPath, $htmlLogPath)) {
        if ((Test-Path -LiteralPath $candidate) -and (Get-Item -LiteralPath $candidate).LastWriteTimeUtc -ge $buildStartedUtc.AddSeconds(-1)) {
            $freshLog = $true
            break
        }
    }
    if ($freshLog) {
        break
    }
    Start-Sleep -Milliseconds 250
}
if (-not $freshLog) {
    throw "Keil did not produce a fresh build log for: $projectPath"
}

if (Test-Path -LiteralPath $logPath) {
    $buildText = Get-Content -LiteralPath $logPath -Raw
    Write-Output $buildText
} elseif (Test-Path -LiteralPath $htmlLogPath) {
    $htmlLog = [IO.File]::ReadAllText($htmlLogPath)
    $preMatch = [regex]::Match($htmlLog, '(?is)<pre>(.*?)</pre>')
    if ($preMatch.Success) {
        $buildText = [Net.WebUtility]::HtmlDecode(($preMatch.Groups[1].Value -replace '<[^>]+>', ''))
        Write-Output $buildText.Trim()
    }
}

if ($buildExitCode -gt 1) {
    throw "Keil build failed with exit code $buildExitCode. Log: $logPath"
}
if ((Test-Path -LiteralPath $htmlLogPath) -and ((Get-Content -LiteralPath $htmlLogPath -Raw) -match '\b([1-9]\d*)\s+Error\(s\)')) {
    throw "Keil build reported errors. Log: $htmlLogPath"
}
if ($buildText -match 'UNRESOLVED EXTERNAL SYMBOL|REFERENCE MADE TO UNRESOLVED EXTERNAL') {
    throw "Keil reported an unresolved external symbol. The flash HEX was not updated. Check the project source list and build log."
}
if (-not (Test-Path -LiteralPath $outputHex)) {
    throw "Keil did not create the expected HEX file: $outputHex"
}

Copy-Item -LiteralPath $outputHex -Destination $flashHex -Force
[IO.File]::SetLastWriteTimeUtc($flashHex, [DateTime]::UtcNow)
Write-Host "Build complete. Flash HEX updated: $flashHex"
if ($buildExitCode -eq 1) {
    Write-Warning 'Keil build completed with warnings. Check the log above.'
}
