; OmniDrop Windows installer (Inno Setup 6).
; Build:  ISCC.exe /DAppVersion=0.2.2 windows\installer\omnidrop.iss
; Output: dist\OmniDrop-Setup.exe

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define AppName "OmniDrop"
#define AppExe "OmniDrop.exe"
#define BuildDir "..\..\build\windows\x64\runner\Release"

[Setup]
AppId={{6F1C2D3E-8A4B-4C5D-9E7F-0A1B2C3D4E5F}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Pongki69
AppPublisherURL=https://github.com/Pongki69/OmniDrop
AppSupportURL=https://github.com/Pongki69/OmniDrop/issues
AppUpdatesURL=https://github.com/Pongki69/OmniDrop/releases
; Per-user install: no admin prompt, and in-app updates can replace files.
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\{#AppName}
DisableProgramGroupPage=yes
DisableDirPage=auto
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
SetupIconFile=..\runner\resources\app_icon.ico
OutputDir=..\..\dist
OutputBaseFilename=OmniDrop-Setup
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Close a running OmniDrop before replacing its files.
CloseApplications=force
RestartApplications=no

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Shortcuts:"

[InstallDelete]
; Remove files from older builds so stale plugins never linger.
Type: filesandordirs; Name: "{app}\data"
Type: files; Name: "{app}\*.dll"

[Files]
Source: "{#BuildDir}\omni_drop.exe"; DestDir: "{app}"; DestName: "{#AppExe}"; Flags: ignoreversion
Source: "{#BuildDir}\*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BuildDir}\data\*"; DestDir: "{app}\data"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
; Normal install: offer to launch at the end.
Filename: "{app}\{#AppExe}"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent
; Silent install (in-app update): relaunch automatically.
Filename: "{app}\{#AppExe}"; Flags: nowait; Check: WizardSilent
