# build-anes.ps1 — rebuild the game's two add-ons (sound and Steam) as files the packager accepts.
#
# WHAT THIS DOES: the game talks to its sound engine (FMOD) and to Steam through two "native
# extensions" (add-ons, .ane files: a small Flash library plus a Windows DLL). The Steam install
# holds them only in unpacked form, under win32\META-INF\AIR\extensions\<id>\, which the packager
# (adt) cannot take as input. This script repacks each one into a proper .ane file in _build\anes\,
# ready for build.ps1 -Target bundle. Nothing in the game folder is changed; it is only read.
#
# HOW: each unpacked add-on holds catalog.xml + library.swf at its top level (together they are the
# contents of a .swc library) and META-INF\ANE\extension.xml + Windows-x86\ (the DLL). Zip the first
# two into a .swc, then let adt build the .ane from the descriptor, the .swc and the DLL folder.
# Measured 2026-10-16 with AIR SDK 51.3.2: adt accepts the 2013 descriptors unchanged.
#
# USAGE:
#   .\scripts\build-anes.ps1
#   .\scripts\build-anes.ps1 -GamePath "D:\Games\The Banner Saga Factions\win32"
#   .\scripts\build-anes.ps1 -KeepSoundLoaded     # with the repair for the crash on closing (#124)

[CmdletBinding(PositionalBinding = $false)]
param(
    [string]$GamePath = "C:\Program Files (x86)\Steam\steamapps\common\The Banner Saga Factions\win32",
    # Package a changed copy of the sound add-on that stays loaded until the game has ended, so the
    # game does not crash when it closes. See patch-sound-addon.ps1.
    [switch]$KeepSoundLoaded,
    # Where the .ane files go. Left out: _build\anes\, where build.ps1 looks for them.
    [string]$OutDir = ""
)

$ErrorActionPreference = "Stop"

if (-not $env:AIR_HOME) { Write-Error "AIR_HOME is not set. Point it at the AIR SDK root."; exit 1 }
$adt = Join-Path $env:AIR_HOME "bin\adt.bat"
if (-not (Test-Path $adt)) { Write-Error "$adt not found. Is AIR_HOME set correctly? ($env:AIR_HOME)"; exit 1 }

$extRoot = Join-Path $GamePath "META-INF\AIR\extensions"
if (-not (Test-Path $extRoot)) { Write-Error "No add-ons found at '$extRoot'. Pass -GamePath."; exit 1 }

$RepoRoot = Split-Path $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $RepoRoot "_build\anes" }
$OutDir   = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir)
# A new name each time: this folder is deleted at the end, so it must never be one somebody else made.
$workRoot = Join-Path ([IO.Path]::GetTempPath()) "build-anes-$([guid]::NewGuid())"
# Windows' own tar, by its full path: started from Git Bash, plain "tar.exe" is Git's, which cannot
# make a zip and reads "C:" as another computer's name.
$tar = Join-Path $env:SystemRoot "System32\tar.exe"
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

try {
    foreach ($ext in Get-ChildItem $extRoot -Directory) {
        $id   = $ext.Name
        $work = Join-Path $workRoot $id
        New-Item -ItemType Directory -Path $work -Force | Out-Null

        # The .swc is just a zip of these two files. tar.exe ships with Windows 10 and later.
        Push-Location $ext.FullName
        try {
            & $tar -a -c -f (Join-Path $work "library.zip") catalog.xml library.swf
            if ($LASTEXITCODE -ne 0) { throw "zipping the library for $id failed" }
        } finally { Pop-Location }
        $swc = Join-Path $work "library.swc"
        Move-Item (Join-Path $work "library.zip") $swc

        $ane  = Join-Path $OutDir "$id.ane"
        $desc = Join-Path $ext.FullName "META-INF\ANE\extension.xml"
        $dlls = Join-Path $ext.FullName "META-INF\ANE\Windows-x86"
        if ($KeepSoundLoaded -and $id -eq "air.fmod.ane.FmodContext") {
            $changed = Join-Path $work "Windows-x86"
            Copy-Item $dlls $changed -Recurse
            $copy = Join-Path $changed "NativeFmod.dll"
            Remove-Item $copy -Force
            & (Join-Path $PSScriptRoot "patch-sound-addon.ps1") -InPath (Join-Path $dlls "NativeFmod.dll") -OutPath $copy
            if ($LASTEXITCODE -ne 0) { Write-Error "Could not make the changed sound add-on."; exit 1 }
            $dlls = $changed
        }
        if (Test-Path $ane) { Remove-Item $ane -Force }
        & $adt -package -target ane $ane $desc -swc $swc -platform Windows-x86 -C $dlls .
        if ($LASTEXITCODE -ne 0) { Write-Error "adt could not build $id.ane"; exit 1 }
        Write-Host "Built $ane" -ForegroundColor Green
    }
} finally {
    if (Test-Path -LiteralPath $workRoot) { Remove-Item -LiteralPath $workRoot -Recurse -Force }
}
