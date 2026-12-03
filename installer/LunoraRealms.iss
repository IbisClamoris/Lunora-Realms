#define MyAppName "Lunora Realms"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "IbisClamoris"
#define MyAppExeName "lunora_realms.exe"
[Setup]
AppId={{B1E2A2B0-2B2C-4D56-9F21-7D8B3A1E6C42}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={localappdata}\Programs\Lunora Realms
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=Lunora-Realms-Setup-1.0.0
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64
UninstallDisplayIcon={app}\{#MyAppExeName}
[Tasks]
Name: "desktopicon"; Description: "Создать ярлык на рабочем столе"; GroupDescription: "Дополнительные ярлыки:"; Flags: unchecked
[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{group}\Lunora Realms"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\Lunora Realms"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon
[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Запустить Lunora Realms"; Flags: postinstall nowait skipifsilent
