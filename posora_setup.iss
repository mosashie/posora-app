; windows/installer/posora_setup.iss
;
; Run this in Inno Setup (free, Windows-only: jrsoftware.org/isinfo.php)
; AFTER you've run `flutter build windows --release` on your Windows
; machine. Open this file in the Inno Setup Compiler and click Compile —
; the finished installer appears in installer_output\.
;
; ── One-time setup before your FIRST build ──────────────────────────────
; 1. Generate a GUID: in Inno Setup, Tools menu -> Generate GUID. Paste it
;    below in place of the placeholder. NEVER change this GUID again in
;    future versions — it's how Windows/Inno Setup recognizes "this is
;    still Posora" and correctly upgrades in place instead of installing
;    a confusing second copy.
; 2. Check build\windows\x64\runner\Release\ after your first
;    `flutter build windows --release` and confirm the .exe is actually
;    named posora.exe — if it's named something else, update every
;    "posora.exe" reference below to match.
;
; ── Every release after that ────────────────────────────────────────────
; 1. Bump the version in pubspec.yaml (e.g. 1.0.0+1 -> 1.1.0+2)
; 2. Bump AppVersion below to match (just the version part, e.g. "1.1.0")
; 3. flutter build windows --release
; 4. Compile this script
; 5. Update the app_meta/latest Firestore doc to the new version number

#define MyAppName "Posora"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Mellitron Tech"
#define MyAppExeName "posora.exe"

[Setup]
; ⚠️ Replace with your own generated GUID — keep the braces, keep it forever
AppId={{PASTE-YOUR-GENERATED-GUID-HERE}}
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
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Uninstall {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
; Let other PCs in the shop reach this PC when it is the main PC (Multi-PC).
; Private/domain networks only; data port 8765 (TCP) and finder port 8766 (UDP).
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""Posora Multi-PC"" dir=in action=allow protocol=TCP localport=8765 profile=private,domain"; Flags: runhidden; StatusMsg: "Allowing Posora on the shop network..."
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""Posora Multi-PC finder"" dir=in action=allow protocol=UDP localport=8766 profile=private,domain"; Flags: runhidden
Filename: "{app}\{#MyAppExeName}"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Posora Multi-PC"""; Flags: runhidden; RunOnceId: "DelFw1"
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Posora Multi-PC finder"""; Flags: runhidden; RunOnceId: "DelFw2"
