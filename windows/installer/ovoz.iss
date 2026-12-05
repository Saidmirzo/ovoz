; Ovoz installer (Inno Setup 6). Built by .github/workflows/release.yml.
#define AppVersion GetEnv("OVOZ_VERSION")
#if AppVersion == ""
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{8E6F3C2A-4B1D-4C55-9A61-0B5E0F4D2A11}
AppName=Ovoz
AppVersion={#AppVersion}
AppPublisher=Saidmirzo
AppPublisherURL=https://github.com/Saidmirzo/ovoz
DefaultDirName={autopf}\Ovoz
DefaultGroupName=Ovoz
DisableProgramGroupPage=yes
OutputDir=..\..\dist
OutputBaseFilename=Ovoz-windows-setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\ovoz.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "autostart"; Description: "Start Ovoz with Windows (runs in the tray)"; GroupDescription: "Startup:"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Ovoz"; Filename: "{app}\ovoz.exe"
Name: "{autodesktop}\Ovoz"; Filename: "{app}\ovoz.exe"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "Ovoz"; ValueData: """{app}\ovoz.exe"" --hidden"; Flags: uninsdeletevalue; Tasks: autostart

[Run]
Filename: "{app}\ovoz.exe"; Description: "{cm:LaunchProgram,Ovoz}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "taskkill"; Parameters: "/IM ovoz.exe /F"; Flags: runhidden; RunOnceId: "KillOvoz"
