[Setup]
AppId=UnCoverOne.WebPStudio
AppName=WebP Studio
AppVersion=6.0.0
AppPublisher=UnCoverOne
DefaultDirName={localappdata}\Programs\WebP Studio
DefaultGroupName=WebP Studio
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..
OutputBaseFilename=WebPStudio-Setup-x64
Compression=lzma2/ultra64
SolidCompression=yes
SetupIconFile=..\assets\icon.ico
UninstallDisplayIcon={app}\WebPStudio.exe
WizardStyle=modern

[Files]
Source: "..\dist\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\WebP Studio"; Filename: "{app}\WebPStudio.exe"

[Run]
Filename: "{app}\WebPStudio.exe"; Description: "Launch WebP Studio"; Flags: nowait postinstall skipifsilent
