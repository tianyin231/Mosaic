# Mosaic：生成安卓正式版的签名文件（P2-13，docs/RELEASE.md）。只运行一次，在 Windows 上运行
#
# 用法（在 PowerShell 里运行这一行）：
#   powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\release\android-key.ps1
#
# 会做这些事：
#   1. 问你签名文件放哪（默认放在项目外面：你的用户文件夹\mosaic-keys\mosaic-release.jks）和密码
#   2. 用 Android Studio 自带的 keytool 生成签名文件
#   3. 写 android\key.properties（编译正式版时用；不会提交到 git，也不会同步给 AI）
#
# ⚠️ 签名文件和密码一定要备份到至少两个地方（比如网盘 + U 盘）。
#    丢了以后，手机上装好的 Mosaic 就再也没法覆盖升级，只能卸载重装，里面的数据会清空。

$ErrorActionPreference = 'Stop'
$ProjectDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

function Write-Step([string]$Text) { Write-Host ''; Write-Host "==> $Text" -ForegroundColor Cyan }
function Write-Ok([string]$Text)   { Write-Host "    [OK] $Text" -ForegroundColor Green }
function Write-Warn([string]$Text) { Write-Host "    [!] $Text" -ForegroundColor Yellow }

function Stop-WithError([string]$Text) {
  Write-Host ''
  Write-Host "[X] $Text" -ForegroundColor Red
  Write-Host '    把这个窗口里的内容复制给 AI，让它帮你看看。'
  Read-Host '按回车键关闭'
  exit 1
}

# 运行 flutter 命令；失败时停下来
function Invoke-Flutter([string[]]$Arguments) {
  & flutter @Arguments
  if ($LASTEXITCODE -ne 0) { Stop-WithError ("flutter " + ($Arguments -join ' ') + " 失败了") }
}

# pubspec.yaml 里的版本号：返回 @(名字, 编号)，比如 @('0.2.0', '2')
function Get-AppVersion {
  $m = Select-String -Path (Join-Path $ProjectDir 'pubspec.yaml') -Pattern '^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)' | Select-Object -First 1
  if (-not $m) { Stop-WithError 'pubspec.yaml 里没找到「version: x.y.z+n」这一行' }
  return @($m.Matches[0].Groups[1].Value, $m.Matches[0].Groups[2].Value)
}

# 找 keytool：Android Studio 自带的 Java（flutter doctor -v 里的「Java binary at」）
function Find-Keytool {
  $ErrorActionPreference = 'Continue'
  $doctor = & flutter doctor -v 2>&1 | Out-String
  $ErrorActionPreference = 'Stop'
  if ($doctor -match '(?m)Java binary at:\s*(.+?)\s*$') {
    $p = Join-Path (Split-Path $Matches[1].Trim()) 'keytool.exe'
    if (Test-Path $p) { return $p }
  }
  if ($env:JAVA_HOME) {
    $p = Join-Path $env:JAVA_HOME 'bin\keytool.exe'
    if (Test-Path $p) { return $p }
  }
  $cmd = Get-Command keytool -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  return $null
}

function Read-Password([string]$Prompt) {
  $secure = Read-Host $Prompt -AsSecureString
  $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
  finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

Set-Location $ProjectDir
$keyProps = Join-Path $ProjectDir 'android\key.properties'
if (Test-Path $keyProps) {
  Stop-WithError ("android\key.properties 已经有了，说明签名文件生成过，不要再生成新的" +
    "（换了签名，手机上的正式版就没法升级了）。真要重来，先问问 AI。")
}

Write-Step '1/3 找 keytool（Android Studio 自带）'
$keytool = Find-Keytool
if (-not $keytool) { Stop-WithError '找不到 keytool.exe。确认 Android Studio 装好了，flutter doctor 里 Android 那项是绿的。' }
Write-Ok $keytool

Write-Step '2/3 签名文件放哪、密码'
$default = Join-Path $HOME 'mosaic-keys\mosaic-release.jks'
$path = Read-Host "    签名文件的位置（直接回车用默认：$default）"
if (-not $path) { $path = $default }
$path = [IO.Path]::GetFullPath($path)
if ($path.StartsWith($ProjectDir, [StringComparison]::OrdinalIgnoreCase)) {
  Stop-WithError '签名文件不要放在项目文件夹里，换一个地方'
}
if (Test-Path -LiteralPath $path) { Stop-WithError "$path 已经存在了。不要覆盖它，换一个文件名或者先问问 AI。" }

Write-Host '    密码：至少 6 位，只用英文字母、数字和常见符号（不要用中文、空格和 \）。'
Write-Host '    输入时屏幕上不显示，正常。这个密码也要记下来、和签名文件一起备份。'
$pw = Read-Password '    密码'
if ($pw.Length -lt 6) { Stop-WithError '密码太短了（至少 6 位）' }
if ($pw -notmatch '^[\x21-\x7E]+$' -or $pw.Contains('\')) { Stop-WithError '密码里有中文、空格或 \，换一个' }
$pw2 = Read-Password '    再输一遍'
if ($pw -ne $pw2) { Stop-WithError '两次输入的密码不一样' }

Write-Step '3/3 生成签名文件、写 android\key.properties'
New-Item -ItemType Directory -Force -Path (Split-Path $path) | Out-Null
& $keytool -genkeypair -v -keystore $path -storetype PKCS12 -keyalg RSA -keysize 2048 `
  -validity 10000 -alias mosaic -storepass $pw -keypass $pw -dname 'CN=Mosaic'
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $path)) { Stop-WithError 'keytool 生成签名文件失败了' }

$storeFile = $path -replace '\\', '/'
$text = "storePassword=$pw`nkeyPassword=$pw`nkeyAlias=mosaic`nstoreFile=$storeFile`n"
# UTF-8 写（路径里可能有中文，build.gradle.kts 按 UTF-8 读）；不要 BOM（PowerShell 的 UTF8 默认会加）
[IO.File]::WriteAllText($keyProps, $text, (New-Object Text.UTF8Encoding($false)))
Write-Ok "签名文件：$path"
Write-Ok "签名信息：$keyProps"

Write-Host ''
Write-Host '================ 现在马上备份 ================' -ForegroundColor Yellow
Write-Host "把这两样东西复制到至少两个地方（比如网盘 + U 盘）："
Write-Host "  1. 签名文件  $path"
Write-Host "  2. 密码（就是刚才输入的那个；android\key.properties 里也写着）"
Write-Host '丢了以后，装好的 Mosaic 正式版就没法升级，只能卸载重装（数据会清空）。'
Write-Host '==============================================' -ForegroundColor Yellow
Start-Process explorer.exe -ArgumentList "/select,`"$path`""
