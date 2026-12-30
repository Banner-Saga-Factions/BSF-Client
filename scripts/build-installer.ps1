# Builds the Windows setup file and small update file for our rebuilt game (BSF-Custom-Server #47,
# BSF-Client #141).
#
# WHAT THIS DOES: gathers the self-contained game folder made by build.ps1 -Target bundle and the
# game's art and sound folders (assets\, gui\) from a Steam install or installed community copy into
# _build\installer-stage\, then has Inno Setup (a free installer maker) pack them into:
#   - _build\installer\BSF-Client-Setup-<version>.exe   (full setup file, ~740 MiB)
#   - _build\installer\BSF-Client-Update-<version>.exe  (small update file, ~8 MiB, win32\ only)
# The source game folder is only read, never changed.
#
# Before building the small update file, the script checks assets\ and gui\ against
# installer\assets-baseline.json. If art or sound changed, it stops so players are not given a
# small update that would break the game. Pass -FullOnly when a release intentionally changes
# assets\ or gui\.
#
# WHY: the AIR SDK licence (section 6.1) forbids handing out a program that "runs without
# installation", so players get a real installer, not a zip. See docs/build-workflow.md,
# "Windows installer".
#
# Usage (build the bundle first, and again after every commit - the commit check rebuilds the
# game file, which leaves an older bundle out of date):
#   $env:AIR_HOME="C:\AirSDK\AIRSDK_51.3.2"; .\scripts\build.ps1 -Target bundle
#   .\scripts\build-installer.ps1 -GamePath "$env:LOCALAPPDATA\Programs\tbs_factions_strand\win32"
#   .\scripts\build-installer.ps1 -FullOnly -GamePath "D:\new-art\win32" -LaunchArgs "" -PrivacyUrl https://example.org/privacy
#
# The version is not an option here. It is NUMBER in src/game/cfg/SetupVersion.as, and build.ps1
# writes it beside the bundle, so the setup file and the game inside it always agree (#139).
#
# Prerequisites:
#   - Inno Setup 6.3 or later: winget install JRSoftware.InnoSetup (free for non-commercial use)
#   - _build\bundle\win32 from build.ps1 -Target bundle

[CmdletBinding(PositionalBinding = $false)]   # an option it does not know is refused, not ignored
param(
    # The options the Start-menu shortcut passes to the game. The default is for local testing.
    [string]$LaunchArgs = "--steam true --server http://localhost:8082/",
    # Shown to the player before installing. Licence section 6.4 also wants the address shown
    # inside the game, which this page does not do (BSF-Custom-Server #377).
    [string]$PrivacyUrl = "(privacy policy address to come - BSF-Custom-Server #377)",
    # The win32 folder of the Steam install or of an installed community copy. assets\ and gui\ come
    # from the folder above it. An unmodified Steam copy does not match installer\assets-baseline.json.
    [string]$GamePath   = "C:\Program Files (x86)\Steam\steamapps\common\The Banner Saga Factions\win32",
    # Inno Setup's command-line compiler. Found automatically when left out.
    [string]$IsccPath   = "",
    # Build only the full setup file (skip the small update file, e.g. when art or sound changed).
    [switch]$FullOnly,
    # Path to the art and sound fingerprint file. Defaults to installer\assets-baseline.json.
    [string]$BaselinePath = ""
)

$RepoRoot  = Split-Path $PSScriptRoot
$BuildDir  = Join-Path $RepoRoot "_build"
$BundleDir = Join-Path $BuildDir "bundle\win32"
$VersionFile = Join-Path $BuildDir "bundle\setup-version.txt"
$StageDir  = Join-Path $BuildDir "installer-stage"
$InfoFile  = Join-Path $BuildDir "installer-info.txt"
$UpdateInfoFile = Join-Path $BuildDir "installer-update-info.txt"
$OutDir    = Join-Path $BuildDir "installer"
$IssFile   = Join-Path $RepoRoot "installer\bsf-factions.iss"
# The full path: the fingerprint needs each file's path below this folder.
$GameRoot  = Split-Path $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($GamePath)
if (-not $BaselinePath) {
    $BaselinePath = Join-Path $RepoRoot "installer\assets-baseline.json"
}

function Get-AssetTreeHash([string]$RootDir) {
    $entries = [System.Collections.Generic.List[object]]::new()
    foreach ($folder in @("assets", "gui")) {
        $dirPath = Join-Path $RootDir $folder
        # Not Get-ChildItem: it spells out short folder names (A-LONG~1), so its paths may not start with $RootDir.
        foreach ($file in [System.IO.Directory]::GetFiles($dirPath, "*", [System.IO.SearchOption]::AllDirectories)) {
            $rel = $file.Substring($RootDir.Length).TrimStart('\', '/').Replace('\', '/').ToLowerInvariant()
            $entries.Add([pscustomobject]@{ Rel = $rel; FullName = $file; Length = ([System.IO.FileInfo]$file).Length })
        }
    }
    $arr = $entries.ToArray()
    [Array]::Sort($arr, [System.Comparison[object]]{
        param($a, $b)
        [string]::CompareOrdinal($a.Rel, $b.Rel)
    })
    $hasher = [System.Security.Cryptography.IncrementalHash]::CreateHash([System.Security.Cryptography.HashAlgorithmName]::SHA256)
    $buf = New-Object byte[] 65536
    $utf8 = [System.Text.Encoding]::UTF8
    try {
        foreach ($e in $arr) {
            $header = $utf8.GetBytes("$($e.Rel)`0$($e.Length)`n")
            $hasher.AppendData($header)
            $fs = [System.IO.File]::OpenRead($e.FullName)
            try {
                while (($read = $fs.Read($buf, 0, $buf.Length)) -gt 0) {
                    $hasher.AppendData($buf, 0, $read)
                }
            } finally {
                $fs.Dispose()
            }
        }
        $hashBytes = $hasher.GetHashAndReset()
    } finally {
        $hasher.Dispose()
    }
    return @{
        Sha256    = [BitConverter]::ToString($hashBytes).Replace('-', '').ToLowerInvariant()
        FileCount = $arr.Length
    }
}

# -- Checks ------------------------------------------------------------------------------------
if (-not (Test-Path $VersionFile)) {
    Write-Error "No version at '$VersionFile'. Run: .\scripts\build.ps1 -Target bundle"; exit 1
}
$Version = [IO.File]::ReadAllText($VersionFile).Trim()
if ($Version -notmatch '^\d+\.\d+\.\d+$') {
    Write-Error "'$VersionFile' does not hold three numbers. Run: .\scripts\build.ps1 -Target bundle"; exit 1
}
# Above the original game's, so it is never mistaken for Stoic's release.
if ([version]$Version -le [version]"1.10.51") {
    Write-Error "Version $Version is not above the original game's 1.10.51. Raise NUMBER in SetupVersion.as."; exit 1
}

# Remove an earlier update file of this version, so a run that stops or skips it cannot leave an old
# one beside a new setup file.
$update = Join-Path $OutDir "BSF-Client-Update-$Version.exe"
if (Test-Path -LiteralPath $update) { Remove-Item -LiteralPath $update -Force -ErrorAction Stop }

if (-not $IsccPath) {
    $found = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    $candidates = @()
    if ($found) { $candidates += $found.Source }
    $candidates += (Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 6\ISCC.exe")
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} "Inno Setup 6\ISCC.exe") }
    $IsccPath = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $IsccPath -or -not (Test-Path $IsccPath)) {
    Write-Error "Inno Setup not found. Install it with: winget install JRSoftware.InnoSetup (or pass -IsccPath)."; exit 1
}

$bundleSwf = Join-Path $BundleDir "app.game.air.swf"
if (-not (Test-Path $bundleSwf)) {
    Write-Error "No bundle at '$BundleDir'. Run: .\scripts\build.ps1 -Target bundle"; exit 1
}
$latestSwf = Join-Path $BuildDir "app.game.air.swf"
if ((Test-Path $latestSwf) -and ((Get-Item $bundleSwf).LastWriteTime -lt (Get-Item $latestSwf).LastWriteTime)) {
    Write-Error "The bundle is older than the latest compiled game (a commit rebuilds it). Run: .\scripts\build.ps1 -Target bundle"; exit 1
}
foreach ($d in @("assets", "gui")) {
    if (-not (Test-Path (Join-Path $GameRoot $d))) {
        Write-Error "Missing '$d' beside '$GamePath'. Pass -GamePath (the win32 folder of the Steam install or of an installed community copy)."; exit 1
    }
}

$baseline = $null
if (-not $FullOnly) {
    if (-not (Test-Path $BaselinePath)) {
        Write-Error "Missing asset baseline at '$BaselinePath'. Restore it or pass -FullOnly."; exit 1
    }
    $baseline = Get-Content -Raw -LiteralPath $BaselinePath | ConvertFrom-Json
    if ($baseline.minVersion -notmatch '^\d+\.\d+\.\d+$' -or
        $baseline.sha256 -notmatch '^[0-9a-fA-F]{64}$' -or
        [int]$baseline.fileCount -le 0) {
        Write-Error "Asset baseline '$BaselinePath' is invalid (expected minVersion, positive fileCount, and 64-hex sha256)."; exit 1
    }
    if ([version]$Version -lt [version]$baseline.minVersion) {
        Write-Error "Version $Version is older than the baseline minimum $($baseline.minVersion) in '$BaselinePath'."; exit 1
    }
    Write-Host "Checking assets and gui against $BaselinePath ..."
    $actual = Get-AssetTreeHash $GameRoot
    $expectedHash = $baseline.sha256.ToLowerInvariant()
    if ($actual.FileCount -ne [int]$baseline.fileCount -or $actual.Sha256 -ne $expectedHash) {
        Write-Error ("The art or sound folders (assets\ and gui\) in '$GameRoot' differ from the baseline, so a small update file would not be enough.`n" +
            "Expected: $($baseline.fileCount) files, SHA-256 $expectedHash`n" +
            "Actual:   $($actual.FileCount) files, SHA-256 $($actual.Sha256)`n" +
            "If nobody meant to change them, pass -GamePath with an installed community copy's win32 folder: an " +
            "unmodified Steam copy does not match.`n" +
            "If the change is meant, pass -FullOnly to build only the full setup file.")
        exit 1
    }
}

# -- Stage -------------------------------------------------------------------------------------
# robocopy /MIR makes each stage folder an exact copy, and only copies what changed since the
# last run. Exit codes below 8 mean success. /R:2 /W:2 gives up on a locked file after two short
# retries instead of robocopy's default of a million.
function Copy-Mirror($from, $to, $extra) {
    & robocopy $from $to /MIR /NFL /NDL /NJH /NJS /NP /R:2 /W:2 @extra | Out-Null
    if ($LASTEXITCODE -ge 8) { Write-Error "Copying '$from' failed (robocopy $LASTEXITCODE)."; exit 1 }
}
Write-Host "Staging files in $StageDir ..."
# Never ship the test helper (mods\), the backup of the original game file, or the SDK's tools.
Copy-Mirror $BundleDir (Join-Path $StageDir "win32") @("/XD", "mods", "/XF", "bk-app.game.air.swf", "adl*.exe", "adt*")
Copy-Mirror (Join-Path $GameRoot "assets") (Join-Path $StageDir "assets") @()
Copy-Mirror (Join-Path $GameRoot "gui") (Join-Path $StageDir "gui") @()

$tools = Get-ChildItem $StageDir -Recurse -File -Include "adl*.exe", "adt*" -ErrorAction SilentlyContinue
if ($tools) {
    Write-Error "The SDK's own tools must never be shipped (licence 3.3(a)(iv)): $($tools.FullName -join ', ')"; exit 1
}

# The page the player reads before installing. Plain ASCII, which Inno shows as-is.
$info = @"
Factions (The Banner Saga Community Version) - version $Version

This installs a community-maintained copy of Banner Saga: Factions that plays on the
community server. It does not change a Steam copy you already have. Saved games are
shared with the Steam copy.

Privacy policy: $PrivacyUrl

When the game starts you will see the HARMAN logo. HARMAN makes
the Adobe AIR runtime the game is built on, and its free licence requires the logo.
"@
[IO.File]::WriteAllText($InfoFile, ($info -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)

# -- Build -------------------------------------------------------------------------------------
Write-Host "Building the setup file with $IsccPath ..."
& $IsccPath /Q "/DAppVersion=$Version" "/DLaunchArgs=$LaunchArgs" "/DStageDir=$StageDir" `
    "/DInfoFile=$InfoFile" "/DOutputDir=$OutDir" $IssFile
if ($LASTEXITCODE -ne 0) { Write-Error "Inno Setup failed (ISCC $LASTEXITCODE)."; exit 1 }

$setup = Join-Path $OutDir "BSF-Client-Setup-$Version.exe"
if (-not (Test-Path $setup)) { Write-Error "Inno Setup reported success but wrote no '$setup'."; exit 1 }
$hash  = (Get-FileHash -Algorithm SHA256 $setup).Hash.ToLower()
$sizeMib = [math]::Round((Get-Item $setup).Length / 1MB)
Write-Host ""
Write-Host "Done. Output: $setup ($sizeMib MiB)" -ForegroundColor Green
Write-Host "SHA-256: $hash"

if ($FullOnly) {
    $actual = Get-AssetTreeHash $GameRoot
    Write-Host ""
    Write-Host "Art and sound fingerprint: fileCount $($actual.FileCount), sha256 $($actual.Sha256)"
    Write-Host "If they changed in this release, put these in installer\assets-baseline.json with minVersion $Version."
} else {
    $updateInfo = @"
Factions (The Banner Saga Community Version) - update to version $Version

This small update file updates an already-installed copy (version $($baseline.minVersion) or newer)
to version $Version. It replaces the program files only and leaves the art, sound,
saved games, and any Steam copy untouched.

Privacy policy: $PrivacyUrl

When the game starts you will see the HARMAN logo. HARMAN makes
the Adobe AIR runtime the game is built on, and its free licence requires the logo.
"@
    [IO.File]::WriteAllText($UpdateInfoFile, ($updateInfo -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)

    Write-Host ""
    Write-Host "Building the small update file with $IsccPath ..."
    & $IsccPath /Q "/DAppVersion=$Version" "/DLaunchArgs=$LaunchArgs" "/DStageDir=$StageDir" `
        "/DInfoFile=$UpdateInfoFile" "/DOutputDir=$OutDir" "/DUpdateOnly=1" `
        "/DMinBaseVersion=$($baseline.minVersion)" $IssFile
    if ($LASTEXITCODE -ne 0) { Write-Error "Inno Setup failed for the small update file (ISCC $LASTEXITCODE)."; exit 1 }

    if (-not (Test-Path $update)) { Write-Error "Inno Setup reported success but wrote no '$update'."; exit 1 }
    $updateHash = (Get-FileHash -Algorithm SHA256 $update).Hash.ToLower()
    $updateSizeMib = [math]::Round((Get-Item $update).Length / 1MB)
    Write-Host ""
    Write-Host "Done. Output: $update ($updateSizeMib MiB)" -ForegroundColor Green
    Write-Host "SHA-256: $updateHash"
}
