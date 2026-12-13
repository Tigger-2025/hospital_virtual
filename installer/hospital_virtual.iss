; Instalador de Hospital Virtual (Inno Setup 6.3 o superior).
; Lo compila installer/build.ps1 después de exportar con Godot.
; Instala solo para el usuario actual: no pide permisos de administrador.

#ifndef Version
  #define Version "0.1.0"
#endif
#define Nombre "Hospital Virtual"
#define Ejecutable "HospitalVirtual.exe"

[Setup]
; No cambiar el AppId: con él se reconocen las actualizaciones y la desinstalación.
AppId={{8E0B6C52-3F4A-4D0E-9C57-2B7A1F6D9A31}
AppName={#Nombre}
AppVersion={#Version}
PrivilegesRequired=lowest
; Sin permisos de administrador, {autopf} es %LOCALAPPDATA%\Programs.
DefaultDirName={autopf}\HospitalVirtual
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\build\instalador
OutputBaseFilename=HospitalVirtual_Setup_{#Version}
UninstallDisplayIcon={app}\{#Ejecutable}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Files]
Source: "..\build\export\{#Ejecutable}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\export\HospitalVirtual.pck"; DestDir: "{app}"; Flags: ignoreversion
; JSON editables: la aplicación los lee de aquí antes que los del .pck.
Source: "..\data\*.json"; DestDir: "{app}\data"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#Nombre}"; Filename: "{app}\{#Ejecutable}"; WorkingDir: "{app}"
Name: "{autodesktop}\{#Nombre}"; Filename: "{app}\{#Ejecutable}"; WorkingDir: "{app}"

[Run]
Filename: "{app}\{#Ejecutable}"; Description: "{cm:LaunchProgram,{#Nombre}}"; Flags: nowait postinstall skipifsilent
