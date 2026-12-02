# Mosaic：编译安卓正式版 APK（P2-13，docs/RELEASE.md），在 Windows 上运行
#
# 用法（在 PowerShell 里运行这一行）：
#   powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\release\build-android.ps1
#
# 第一次用之前要先生成签名文件（只做一次）：tools\release\android-key.ps1
# 会做这些事：
#   1. flutter build apk --release --no-tree-shake-icons（只编 arm64，现在的安卓手机都是这种）
#   2. 拷到 build\release\Mosaic-<版本>-arm64.apk
#   3. 手机用 USB 连着的话，问你要不要直接装上（覆盖升级，数据还在）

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

# 从 android\local.properties 找到 Android SDK 里的 adb（不用 Path 里那个旧的）
function Find-Adb {
  $props = Join-Path $ProjectDir 'android\local.properties'
  if (Test-Path $props) {
    foreach ($line in Get-Content $props) {
      if ($line -match '^sdk\.dir=(.+)$') {
        $sdk = $Matches[1] -replace '\\\\', '\' -replace '\\:', ':'
        $p = Join-Path $sdk 'platform-tools\adb.exe'
        if (Test-Path $p) { return $p }
      }
    }
  }
  $cmd = Get-Command adb -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  return $null
}

$PackageId = 'com.mosaic.mosaic'

# adb install，返回输出的文字（同时显示出来）。
# 逐行转成字符串：直接 Out-String 的话，PowerShell 会把 adb 的报错按窗口宽度折行，找不到关键字
function Install-Apk([string]$Adb, [string]$Device, [string]$Apk) {
  $ErrorActionPreference = 'Continue'
  $lines = @(& $Adb -s $Device install -r $Apk 2>&1 | ForEach-Object { "$_" })
  $ErrorActionPreference = 'Stop'
  foreach ($l in $lines) { Write-Host "    $l" }
  return ($lines -join "`n")
}

Set-Location $ProjectDir
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { Stop-WithError '找不到 flutter 命令。请先按 docs/SETUP.md 装好 Flutter。' }

# 签名信息
$keyProps = Join-Path $ProjectDir 'android\key.properties'
if (-not (Test-Path $keyProps)) {
  Stop-WithError ("还没有签名文件。先运行（只要一次）：`n" +
    "      powershell -ExecutionPolicy Bypass -File $ProjectDir\tools\release\android-key.ps1")
}
$utf8 = New-Object Text.UTF8Encoding($false)
$lines = [IO.File]::ReadAllLines($keyProps, $utf8)
$storeFile = $null
foreach ($line in $lines) {
  if ($line -match '^storeFile=(.+)$') { $storeFile = $Matches[1].Trim() }
}
if ($storeFile -and $storeFile.Contains('?')) {
  # 2026-11-25 以前的 android-key.ps1 把路径里的中文写成了「?」。
  # 「?」在 PowerShell 里正好是通配符，能找回真实的路径，只改这一行，密码那几行不动
  $found = @(Resolve-Path -Path $storeFile -ErrorAction SilentlyContinue)
  if ($found.Count -ne 1) {
    Stop-WithError ("android\key.properties 里签名文件路径的中文变成了「?」，自动修不了。`n" +
      "    用记事本打开它，把 storeFile= 那一行改成签名文件的真实路径（用 / 分隔），保存后重新运行。")
  }
  $storeFile = $found[0].ProviderPath -replace '\\', '/'
  $fixed = foreach ($line in $lines) { if ($line -match '^storeFile=') { "storeFile=$storeFile" } else { $line } }
  [IO.File]::WriteAllText($keyProps, (($fixed -join "`n") + "`n"), $utf8)
  Write-Ok '修好了 android\key.properties 里签名文件路径的中文'
}
if (-not $storeFile -or -not (Test-Path -LiteralPath $storeFile)) {
  Stop-WithError "android\key.properties 里写的签名文件找不到：$storeFile`n    如果挪过位置，把那一行改成新的路径（用 / 分隔）。千万别重新生成一个新的签名文件。"
}
Write-Ok "签名文件：$storeFile"

$version, $build = Get-AppVersion
Write-Ok "版本：$version（编号 $build）"

Write-Step '1/2 编译安卓正式版（第一次会比较久）'
Invoke-Flutter @('pub', 'get')
# --no-tree-shake-icons：脚本插件的界面库 rfw 在运行时生成图标，正式版不加这个编译不过（ADR-0015）
Invoke-Flutter @('build', 'apk', '--release', '--target-platform', 'android-arm64', '--no-tree-shake-icons')
$built = Join-Path $ProjectDir 'build\app\outputs\flutter-apk\app-release.apk'
if (-not (Test-Path $built)) { Stop-WithError "没找到 $built" }

$outDir = Join-Path $ProjectDir 'build\release'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$apk = Join-Path $outDir "Mosaic-$version-arm64.apk"
Copy-Item $built $apk -Force
$size = '{0:N1} MB' -f ((Get-Item $apk).Length / 1MB)
Write-Ok "APK：$apk（$size）"

Write-Step '2/2 装到手机上（可选）'
$adb = Find-Adb
$device = $null
if ($adb) {
  $ErrorActionPreference = 'Continue'
  $lines = & $adb devices | Select-Object -Skip 1
  $ErrorActionPreference = 'Stop'
  foreach ($l in $lines) { if ($l -match '^(\S+)\s+device$') { $device = $Matches[1]; break } }
}
if (-not $device) {
  Write-Warn '没找到连着的手机（没连 USB、没开 USB 调试或没授权），跳过。可以把 APK 拷到手机上点开安装'
} else {
  $answer = Read-Host "    找到手机 $device，现在装上吗？(y/n)"
  if ($answer -match '^[yY]') {
    $out = Install-Apk $adb $device $apk
    if ($out -match 'INSTALL_FAILED_UPDATE_INCOMPATIBLE') {
      Write-Warn '手机上已经有一个签名不同的 Mosaic（以前 flutter run 装的调试版），不能直接覆盖。'
      Write-Warn '只有第一次装正式版时会这样，以后都是直接覆盖升级。'
      Write-Warn '要先卸载它：它里面的曲库、设置、歌单会清空（正式版装好后重新添加音乐文件夹）。'
      $confirm = Read-Host '    现在卸载旧的并装上正式版吗？确定的话输入 yes'
      if ($confirm -eq 'yes') {
        $ErrorActionPreference = 'Continue'
        & $adb -s $device uninstall $PackageId 2>&1 | ForEach-Object { Write-Host "    $_" }
        $ErrorActionPreference = 'Stop'
        $out = Install-Apk $adb $device $apk
      } else {
        Write-Warn '没有卸载。也可以自己在手机上卸载「mosaic」，再重新运行这个脚本'
      }
    }
    if ($out -match 'Success') {
      Write-Ok '装好了。手机桌面上的「Mosaic」就是正式版（开发时 flutter run 装的是另一个「Mosaic Dev」）'
    } elseif ($out -match 'INSTALL_FAILED_VERSION_DOWNGRADE') {
      Write-Warn '手机上的版本更新：pubspec.yaml 里 + 后面的编号要比上次大，告诉 AI'
    } elseif ($out -notmatch 'INSTALL_FAILED_UPDATE_INCOMPATIBLE') {
      Write-Warn '安装没成功，把上面的输出复制给 AI 看看'
    }
  }
}

Write-Host ''
Write-Host '================ 完成 ================' -ForegroundColor Cyan
Write-Host "APK：$apk（$size）"
Write-Host '======================================' -ForegroundColor Cyan
