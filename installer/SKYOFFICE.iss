; SKYOFFICE per-user installer (Inno Setup 6.7+).
; Normal builds are driven by tools\release.ps1, which passes AppVersion,
; VersionInfoVersion, StageDir, OutputDir and OutputBaseFilename on the
; ISCC command line. The defaults below allow a manual compile after staging.

#ifndef AppVersion
  #define AppVersion "1.0.2"
#endif
#ifndef VersionInfoVersion
  #define VersionInfoVersion "1.0.2.0"
#endif
#ifndef StageDir
  #define StageDir "..\app\DesktopEditors"
#endif
#ifndef OutputDir
  #define OutputDir "..\dist"
#endif
#ifndef OutputBaseFilename
  #define OutputBaseFilename "SKYOFFICE-Setup-" + AppVersion
#endif

[Setup]
; A dedicated AppId keeps SKYOFFICE separate from any installed ONLYOFFICE.
AppId={{F1D2A3B4-5C6D-4E7F-8A9B-0C1D2E3F4A5B}
AppName=SKYOFFICE
AppVersion={#AppVersion}
AppVerName=SKYOFFICE {#AppVersion}
AppPublisher=SKYOFFICE contributors
VersionInfoVersion={#VersionInfoVersion}
VersionInfoProductVersion={#AppVersion}
VersionInfoTextVersion=SKYOFFICE {#AppVersion}
VersionInfoProductName=SKYOFFICE
VersionInfoCompany=SKYOFFICE contributors
VersionInfoDescription=SKYOFFICE Setup
DefaultDirName={localappdata}\Programs\SKYOFFICE
DefaultGroupName=SKYOFFICE
; Keep the group page enabled: Inno Setup ignores /GROUP when it is disabled.
; The page defaults to SKYOFFICE, and tools\verify_installer.ps1 uses /GROUP to
; install into an isolated test group instead of touching a real installation.
DisableProgramGroupPage=no
DisableWelcomePage=no
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBaseFilename}
SetupIconFile={#StageDir}\app.ico
UninstallDisplayIcon={app}\DesktopEditors.exe
UninstallDisplayName=SKYOFFICE {#AppVersion}
LicenseFile=..\LICENSE
AllowNoIcons=yes
Compression=zip/1
SolidCompression=no
WizardStyle=modern
UsePreviousAppDir=yes
CloseApplications=yes
RestartApplications=no
ChangesAssociations=no

[Languages]
Name: "chinesesimplified"; MessagesFile: "ChineseSimplified.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\SKYOFFICE"; Filename: "{app}\DesktopEditors.exe"; WorkingDir: "{app}"; IconFilename: "{app}\app.ico"; Comment: "启动 SKYOFFICE"
Name: "{group}\用户说明（README）"; Filename: "{app}\README.md"; WorkingDir: "{app}"
Name: "{group}\卸载 SKYOFFICE"; Filename: "{uninstallexe}"; WorkingDir: "{app}"
Name: "{autodesktop}\SKYOFFICE"; Filename: "{app}\DesktopEditors.exe"; WorkingDir: "{app}"; IconFilename: "{app}\app.ico"; Comment: "SKYOFFICE"; Tasks: desktopicon

[Run]
; DesktopEditors needs the runtime directory as its working directory so the
; bundled extra-tools Python can be found. The shortcuts set it explicitly.
Filename: "{app}\DesktopEditors.exe"; Description: "{cm:LaunchProgram,SKYOFFICE}"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Remove files the application generates after installation. Bundled Python is
; uninstalled from a dedicated directory; user documents/settings live outside
; {app} (settings are under %LOCALAPPDATA%\ONLYOFFICE\DesktopEditors) and are
; intentionally left untouched.
Type: files; Name: "{app}\oo-log.txt"
Type: files; Name: "{app}\oo-boot-probe.txt"
Type: filesandordirs; Name: "{app}\logs"
Type: filesandordirs; Name: "{app}\extra-tools\logs"
Type: filesandordirs; Name: "{app}\extra-tools\__pycache__"
Type: filesandordirs; Name: "{app}\extra-tools\python"
