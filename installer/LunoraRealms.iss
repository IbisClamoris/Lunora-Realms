#define AppName "Lunora Realms"
#define AppVersion "1.0.0"
#define AppExe "lunora_realms.exe"
[Setup]
AppId={{B1E2A2B0-2B2C-4D56-9F21-7D8B3A1E6C42}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Lunora
DefaultDirName={localappdata}\Programs\Lunora Realms
DefaultGroupName=Lunora Realms
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesInstallIn64BitMode=x64
OutputDir=..\build\installer
OutputBaseFilename=Lunora-Realms-Payload
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UsePreviousAppDir=yes
CloseApplications=yes
RestartIfNeededByRun=no
Uninstallable=yes
[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"
[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{group}\Lunora Realms"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\Lunora Realms"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon
[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,Lunora Realms}"; Flags: nowait postinstall skipifsilent
