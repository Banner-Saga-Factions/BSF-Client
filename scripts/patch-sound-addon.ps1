# patch-sound-addon.ps1 - make a copy of the sound add-on that stays loaded until the game has ended (#124).
#
# WHY: the game crashes when it closes. Windows removes the sound add-on (NativeFmod.dll), and the FMOD
# sound library with it, while FMOD is still playing on its own threads. The full story and the
# measurements are in docs/architecture.md, "Why the game crashes when it closes".
#
# WHAT THIS DOES: changes 32 bytes in a COPY of the add-on. When the changed add-on starts, it first
# asks Windows to load it once more. Windows counts those requests and only removes a library when
# the count reaches zero, so the add-on and FMOD now stay until the program itself has ended.
# Nothing else about the add-on changes.
#
# The add-on is Stoic's file from 2013. It is not in this repository, and neither is the changed
# copy: this script makes it from the builder's own Steam install, which is only read. It checks the
# file's fingerprint (SHA-256) before and after, and writes nothing if either is not what it knows.
# It never writes over a file that is already there.
#
# USAGE (normally run for you by build-anes.ps1 -KeepSoundLoaded):
#   .\scripts\patch-sound-addon.ps1 -InPath <shipped NativeFmod.dll> -OutPath <changed copy>
# The copy must be called NativeFmod.dll: the changed add-on asks for itself by that name.

[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][string]$InPath,
    [Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][string]$OutPath
)

$ErrorActionPreference = "Stop"

$Shipped  = "81e965832d01afa6a56f670d26cb2d73258b4e8e1622728915df248980ce773d"
$Repaired = "d18d38af3a07adab39dc20734f796f4b8e162a3e4fd7600ad1f16c627df3d589"

function Stop-WithMessage([string]$Text) { [Console]::Error.WriteLine($Text); exit 1 }
function Get-Fingerprint([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { -join ($sha.ComputeHash($Bytes) | ForEach-Object { $_.ToString("x2") }) } finally { $sha.Dispose() }
}

if (-not (Test-Path -LiteralPath $InPath -PathType Leaf)) { Stop-WithMessage "No file at '$InPath'." }
$in  = (Resolve-Path -LiteralPath $InPath).ProviderPath
$out = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutPath)
if ($in -eq $out) { Stop-WithMessage "-InPath and -OutPath are the same file. The shipped add-on is never changed in place." }
if ((Split-Path $out -Leaf) -ne "NativeFmod.dll") { Stop-WithMessage "-OutPath must end in NativeFmod.dll." }
if (Test-Path -LiteralPath $out) { Stop-WithMessage "There is already a file at '$out'. Nothing was written." }

$bytes = [IO.File]::ReadAllBytes($in)
$found = Get-Fingerprint $bytes
if ($found -ne $Shipped) { Stop-WithMessage "'$in' is not the sound add-on this script knows (fingerprint $found). Nothing was written." }

# 1. The add-on's start routine begins with a call that prints a debug message. Point that call at
#    the new code below. (File position 0x21c9 holds where the call goes.)
$call = [byte[]](0x73, 0x11, 0x01, 0x00)
[Array]::Copy($call, 0, $bytes, 0x21c9, $call.Length)

# 2. The new code, in unused space after the add-on's own (file position 0x13340, runs at
#    0x10013f40). It works out where it is, because Windows may load the add-on anywhere.
$code = [byte[]](
    0xE8, 0x00, 0x00, 0x00, 0x00,             # call the next line
    0x58,                                     # pop eax: eax is now this line's address
    0x8D, 0x88, 0x13, 0x00, 0x00, 0x00,       # lea ecx, [eax+0x13]: the name below
    0x51,                                     # push ecx
    0xFF, 0x90, 0x2F, 0x01, 0x00, 0x00,       # call LoadLibraryW, which the add-on already imports
    0xE9, 0x85, 0x43, 0xFF, 0xFF              # go on to the debug message, as before
) + [Text.Encoding]::Unicode.GetBytes("NativeFmod.dll")
[Array]::Copy($code, 0, $bytes, 0x13340, $code.Length)

$made = Get-Fingerprint $bytes
if ($made -ne $Repaired) { Stop-WithMessage "The changed copy came out wrong (fingerprint $made). Nothing was written." }
[IO.File]::WriteAllBytes($out, $bytes)
Write-Host "Made $out" -ForegroundColor Green
exit 0
