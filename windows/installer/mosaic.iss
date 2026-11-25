; Mosaic 的 Windows 安装包（P2-13，ADR-0012），用 Inno Setup 6 编译。
; 平时不直接用它：运行 tools\release\build-windows.ps1，脚本会先编译正式版再调用这里。
;
; 脚本传进来的值：
;   AppVersion   版本号（pubspec.yaml 里 + 前面那段，比如 0.2.0）
;   BuildDir     编译好的正式版文件夹（build\windows\x64\runner\Release）
;   OutputDir    安装包放在哪
;   UseChinese   定义了就用简体中文界面（Inno Setup 自带的 ChineseSimplified.isl）

#ifndef AppVersion
  #error 请运行 tools\release\build-windows.ps1，不要直接编译这个文件
#endif

[Setup]
; AppId 定下来就不能再改：安装新版本时靠它认出「这是同一个软件」，直接覆盖升级
AppId={{7172D6C0-E169-4B24-B9CC-C935ADA3AD65}
AppName=Mosaic
AppVersion={#AppVersion}
AppVerName=Mosaic {#AppVersion}
AppPublisher=Mosaic
VersionInfoVersion={#AppVersion}
; 只给当前用户装，不弹管理员权限：装在 %LOCALAPPDATA%\Programs\Mosaic
PrivilegesRequired=lowest
DefaultDirName={autopf}\Mosaic
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutputDir}
OutputBaseFilename=Mosaic-Setup-{#AppVersion}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\mosaic.exe
UninstallDisplayName=Mosaic
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
; 升级时 Mosaic 还开着的话，先把它关掉
CloseApplications=yes

[Languages]
#ifdef UseChinese
Name: "chinesesimplified"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"
#else
Name: "english"; MessagesFile: "compiler:Default.isl"
#endif

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[InstallDelete]
; 升级前删掉旧版本的界面资源（data 文件夹里只有 App 自带的文件，曲库、设置、歌单不在这里，
; 在 %APPDATA%\com.mosaic\mosaic，卸载和升级都不会动）
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Mosaic"; Filename: "{app}\mosaic.exe"
Name: "{autodesktop}\Mosaic"; Filename: "{app}\mosaic.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\mosaic.exe"; Description: "{cm:LaunchProgram,Mosaic}"; Flags: nowait postinstall skipifsilent
