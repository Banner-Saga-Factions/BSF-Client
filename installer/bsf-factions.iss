; Inno Setup script for the custom Banner Saga: Factions client (BSF-Custom-Server #47, Wave 3a).
;
; WHAT THIS DOES: turns the self-contained game folder (scripts\build.ps1 -Target bundle) plus the
; game's art and sound folders into one setup file. It installs for the current user only, with no
; admin prompt, into %LOCALAPPDATA%\Programs\tbs_factions_strand, and adds a Start-menu entry, an
; optional desktop shortcut, an uninstaller and a line in "Apps & features". With UpdateOnly set, it
; makes the small update file instead, which leaves out the art and sound (BSF-Client #141).
;
; WHY AN INSTALLER: section 6.1 of the AIR SDK licence forbids "any Developer Application that runs
; without installation", so the game folder cannot be handed out as a zip. See
; docs/build-workflow.md, "Windows installer".
;
; Do not build this file by hand: scripts\build-installer.ps1 prepares the folder it reads and
; passes the settings below. The defaults only let the script compile on its own.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef LaunchArgs
  #define LaunchArgs "--steam true --server http://localhost:8082/"
#endif
#ifndef StageDir
  #define StageDir "..\_build\installer-stage"
#endif
#ifndef InfoFile
  #define InfoFile "..\_build\installer-info.txt"
#endif
#ifndef OutputDir
  #define OutputDir "..\_build\installer"
#endif
#ifndef MinBaseVersion
  #define MinBaseVersion "1.13.0"
#endif
#ifndef DownloadUrl
  #define DownloadUrl "https://bsf-server.duckdns.org/download"
#endif

#define AppName "Factions (The Banner Saga Community Version)"
#define GameExe "The Banner Saga Factions.exe"

[Setup]
; The AppId ties every version together, so a newer setup installs over an older one.
; Never change it.
AppId={{C3815D4A-7F3C-4C3B-819D-3C85992BFDA9}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Banner Saga Factions community
AppPublisherURL=https://github.com/Banner-Saga-Factions
AppSupportURL=https://github.com/Banner-Saga-Factions/BSF-Client/issues
VersionInfoVersion={#AppVersion}
; Current user only: no admin prompt, and nothing written outside the user's own folders.
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\tbs_factions_strand
UsePreviousAppDir=yes
DisableProgramGroupPage=yes
; The game and its add-ons are 32-bit.
ArchitecturesAllowed=x86compatible
InfoBeforeFile={#InfoFile}
; Our own icon, so this copy is told apart from the Steam one (BSF-Client #136). The game's .exe
; keeps Stoic's.
SetupIconFile=bsf-community.ico
UninstallDisplayIcon={app}\bsf-community.ico
UninstallDisplayName={#AppName}
OutputDir={#OutputDir}
#ifdef UpdateOnly
OutputBaseFilename=BSF-Client-Update-{#AppVersion}
DisableDirPage=yes
#else
OutputBaseFilename=BSF-Client-Setup-{#AppVersion}
#endif
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[InstallDelete]
; Versions up to 1.13.0 named their shortcuts differently, and Inno does not remove an old shortcut
; when the name changes, so an update would leave two. Exactly these two files.
Type: files; Name: "{userprograms}\The Banner Saga Factions (Community Server).lnk"
Type: files; Name: "{userdesktop}\The Banner Saga Factions (Community Server).lnk"
#ifdef UpdateOnly
; Clear old program files, so none from an earlier version remain. Deleting here, not in [Code], lets
; Setup ask to close a running game first.
Type: filesandordirs; Name: "{app}\win32\*"
#endif

[Files]
Source: "bsf-community.ico"; DestDir: "{app}"; Flags: ignoreversion
; The second guard behind build-installer.ps1: never ship the SDK's own tools (licence 3.3(a)(iv)),
; the original game file kept as a backup, or the test helper in mods\.
Source: "{#StageDir}\win32\*"; DestDir: "{app}\win32"; Flags: recursesubdirs createallsubdirs ignoreversion; Excludes: "bk-app.game.air.swf,adl*.exe,adt*,\mods"
#ifndef UpdateOnly
Source: "{#StageDir}\assets\*"; DestDir: "{app}\assets"; Flags: recursesubdirs createallsubdirs ignoreversion
Source: "{#StageDir}\gui\*"; DestDir: "{app}\gui"; Flags: recursesubdirs createallsubdirs ignoreversion
#endif

[Icons]
; The game must start from inside win32\. Started from another folder (measured with the
; repository's) with --steam true, Steam closes it and opens the 2013 copy in the Steam library.
Name: "{userprograms}\{#AppName}"; Filename: "{app}\win32\{#GameExe}"; Parameters: "{#LaunchArgs}"; WorkingDir: "{app}\win32"; IconFilename: "{app}\bsf-community.ico"
Name: "{userdesktop}\{#AppName}"; Filename: "{app}\win32\{#GameExe}"; Parameters: "{#LaunchArgs}"; WorkingDir: "{app}\win32"; IconFilename: "{app}\bsf-community.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\win32\{#GameExe}"; Parameters: "{#LaunchArgs}"; WorkingDir: "{app}\win32"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent unchecked

; Uninstalling removes only what this setup put in the install folder. The saved games live under
; %APPDATA%\TheBannerSagaFactions, shared with the Steam copy, and are never touched.

#ifdef UpdateOnly
[Code]
const
  UninstallRegKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{C3815D4A-7F3C-4C3B-819D-3C85992BFDA9}_is1';

var
  // The folder the checks below looked at.
  InstallDir: String;

function TryParseNonNegInt(const S: String; var Value: Integer): Boolean;
var
  I: Integer;
  Ch: Char;
begin
  Result := False;
  if Length(S) = 0 then
    Exit;
  for I := 1 to Length(S) do
  begin
    Ch := S[I];
    if (Ch < '0') or (Ch > '9') then
      Exit;
  end;
  Value := StrToIntDef(S, -1);
  Result := Value >= 0;
end;

function TryParseVersion(const S: String; var Maj, Min, Pat: Integer): Boolean;
var
  Trimmed, Rest, P1, P2, P3: String;
  Dot1, Dot2: Integer;
begin
  Result := False;
  Trimmed := Trim(S);
  Dot1 := Pos('.', Trimmed);
  if Dot1 <= 1 then
    Exit;
  P1 := Copy(Trimmed, 1, Dot1 - 1);
  Rest := Copy(Trimmed, Dot1 + 1, Length(Trimmed) - Dot1);
  Dot2 := Pos('.', Rest);
  if Dot2 <= 1 then
    Exit;
  P2 := Copy(Rest, 1, Dot2 - 1);
  P3 := Copy(Rest, Dot2 + 1, Length(Rest) - Dot2);
  if Pos('.', P3) > 0 then
    Exit;
  Result := TryParseNonNegInt(P1, Maj) and TryParseNonNegInt(P2, Min) and TryParseNonNegInt(P3, Pat);
end;

function CompareVersions(A1, A2, A3, B1, B2, B3: Integer): Integer;
begin
  if A1 <> B1 then
  begin
    if A1 < B1 then Result := -1 else Result := 1;
    Exit;
  end;
  if A2 <> B2 then
  begin
    if A2 < B2 then Result := -1 else Result := 1;
    Exit;
  end;
  if A3 <> B3 then
  begin
    if A3 < B3 then Result := -1 else Result := 1;
    Exit;
  end;
  Result := 0;
end;

function GetDirSizeBytes(const Dir: String): Int64;
var
  FindRec: TFindRec;
  SearchPath: String;
  FullPath: String;
begin
  Result := 0;
  SearchPath := AddBackslash(Dir) + '*';
  if FindFirst(SearchPath, FindRec) then
  begin
    try
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') then
        begin
          FullPath := AddBackslash(Dir) + FindRec.Name;
          if (FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
            Result := Result + GetDirSizeBytes(FullPath)
          else
            Result := Result + (Int64(FindRec.SizeHigh) shl 32) + Int64(FindRec.SizeLow);
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
end;

function InitializeSetup(): Boolean;
var
  InstalledVer: String;
  InstMaj, InstMin, InstPat: Integer;
  BaseMaj, BaseMin, BasePat: Integer;
  TgtMaj, TgtMin, TgtPat: Integer;
  Msg: String;
begin
  Result := False;

  if not RegQueryStringValue(HKCU, UninstallRegKey, 'InstallLocation', InstallDir) or
     not RegQueryStringValue(HKCU, UninstallRegKey, 'DisplayVersion', InstalledVer) then
  begin
    Msg := '{#AppName} is not installed yet, so this small update file cannot be used.' + #13#10 + #13#10 +
           'Please download the full setup file (BSF-Client-Setup-{#AppVersion}.exe) from:' + #13#10 +
           '{#DownloadUrl}';
    SuppressibleMsgBox(Msg, mbCriticalError, MB_OK, IDOK);
    Exit;
  end;

  InstallDir := RemoveBackslashUnlessRoot(InstallDir);
  if (InstallDir = '') or
     not DirExists(InstallDir) or
     not DirExists(AddBackslash(InstallDir) + 'assets') or
     not DirExists(AddBackslash(InstallDir) + 'gui') then
  begin
    Msg := '{#AppName} is missing its install folder or its art and sound folders, so this small update file cannot be used.' + #13#10 + #13#10 +
           'Please download the full setup file (BSF-Client-Setup-{#AppVersion}.exe) from:' + #13#10 +
           '{#DownloadUrl}';
    SuppressibleMsgBox(Msg, mbCriticalError, MB_OK, IDOK);
    Exit;
  end;

  if not TryParseVersion('{#MinBaseVersion}', BaseMaj, BaseMin, BasePat) or
     not TryParseVersion('{#AppVersion}', TgtMaj, TgtMin, TgtPat) then
  begin
    Msg := 'This update file has invalid version information and cannot continue.' + #13#10 + #13#10 +
           'Please download the full setup file (BSF-Client-Setup-{#AppVersion}.exe) from:' + #13#10 +
           '{#DownloadUrl}';
    SuppressibleMsgBox(Msg, mbCriticalError, MB_OK, IDOK);
    Exit;
  end;

  if not TryParseVersion(InstalledVer, InstMaj, InstMin, InstPat) or
     (CompareVersions(InstMaj, InstMin, InstPat, BaseMaj, BaseMin, BasePat) < 0) then
  begin
    Msg := 'Your installed version (' + InstalledVer + ') is too old for this small update file. ' +
           'It requires version {#MinBaseVersion} or newer.' + #13#10 + #13#10 +
           'Please download the full setup file (BSF-Client-Setup-{#AppVersion}.exe) from:' + #13#10 +
           '{#DownloadUrl}';
    SuppressibleMsgBox(Msg, mbCriticalError, MB_OK, IDOK);
    Exit;
  end;

  if CompareVersions(InstMaj, InstMin, InstPat, TgtMaj, TgtMin, TgtPat) > 0 then
  begin
    Msg := 'A newer version (' + InstalledVer + ') is already installed. ' +
           'This update to version {#AppVersion} will not overwrite it.' + #13#10 + #13#10 +
           'To repair the game, please download the newest full setup file from:' + #13#10 +
           '{#DownloadUrl}';
    SuppressibleMsgBox(Msg, mbCriticalError, MB_OK, IDOK);
    Exit;
  end;

  Result := True;
end;

// A folder given on the command line (/DIR=) would skip the checks above, and its win32 folder would
// be emptied.
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if CompareText(RemoveBackslashUnlessRoot(ExpandConstant('{app}')), InstallDir) <> 0 then
    Result := 'This small update file can only update the installed game in ' + InstallDir + '.';
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  TotalBytes: Int64;
  SizeKB: Int64;
begin
  if CurStep = ssPostInstall then
  begin
    // Keep "Apps & features" showing the full installed game size instead of only the small update.
    TotalBytes := GetDirSizeBytes(ExpandConstant('{app}'));
    SizeKB := (TotalBytes + 1023) div 1024;
    if SizeKB > 0 then
      RegWriteDWordValue(HKCU, UninstallRegKey, 'EstimatedSize', Cardinal(SizeKB));
  end;
end;
#endif
