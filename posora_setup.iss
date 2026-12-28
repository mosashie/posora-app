; posora_setup.iss — Inno Setup script for the Posora Windows installer.
;
; Built automatically by GitHub (.github/workflows/build-windows.yml) — you do
; not need a Windows PC. The version is passed in by the build
; (/DMyAppVersion=1.0.1); the default below is only used for a manual compile.
;
; AppId below identifies "Posora" to Windows. NEVER change it: it is how a new
; installer knows to update the existing install in place (keeping the shop's
; data, which lives in the user's AppData folder, not in the install folder).

#define MyAppName "Posora"
#ifndef MyAppVersion
  #define MyAppVersion "1.0.0"
#endif
#define MyAppPublisher "Mellitron Tech"
#define MyAppExeName "posora.exe"

[Setup]
AppId={{619070FA-5F96-48A8-8E9A-9530BC021E4A}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
; This is what lets the install wizard show the "choose folder / choose
; drive" page — DefaultDirName is only the pre-filled suggestion, the user
; can still browse to C:\, D:\, F:\, wherever, during setup.
DisableDirPage=no
DisableProgramGroupPage=yes
OutputDir=installer_output
OutputBaseFilename=Posora-Setup-{#MyAppVersion}
Compression=lzma
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\{#MyAppExeName}
#if FileExists("windows\runner\resources\app_icon.ico")
SetupIconFile=windows\runner\resources\app_icon.ico
#endif
; Detects if Posora is currently running and asks to close it before
; installing/upgrading — critical for updates, since Windows can't
; overwrite a running .exe's files.
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional shortcuts:"

[Files]
; Everything flutter build windows produced — the exe, the Flutter engine
; dll, data/ folder with your assets, all of it.
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

; Microsoft Visual C++ runtime (Flutter apps need it; a clean Windows PC may not
; have it). The build downloads vc_redist.x64.exe next to this script.
#if FileExists("vc_redist.x64.exe")
Source: "vc_redist.x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall
#endif

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Uninstall {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
#if FileExists("vc_redist.x64.exe")
Filename: "{tmp}\vc_redist.x64.exe"; Parameters: "/install /quiet /norestart"; Flags: waituntilterminated runhidden; StatusMsg: "Installing Microsoft runtime..."
#endif
; Let other PCs in the shop reach this PC when it is the main PC (Multi-PC).
; Private/domain networks only; data port 8765 (TCP) and finder port 8766 (UDP).
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""Posora Multi-PC"" dir=in action=allow protocol=TCP localport=8765 profile=private,domain"; Flags: runhidden; StatusMsg: "Allowing Posora on the shop network..."
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""Posora Multi-PC finder"" dir=in action=allow protocol=UDP localport=8766 profile=private,domain"; Flags: runhidden
Filename: "{app}\{#MyAppExeName}"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Posora Multi-PC"""; Flags: runhidden; RunOnceId: "DelFw1"
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Posora Multi-PC finder"""; Flags: runhidden; RunOnceId: "DelFw2"
