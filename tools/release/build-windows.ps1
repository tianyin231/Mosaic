# Mosaic：编译 Windows 正式版，做成安装包（P2-13，docs/RELEASE.md），在 Windows 上运行
#
# 用法（在 PowerShell 里运行这一行）：
#   powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\release\build-windows.ps1
#
# 第一次用之前要装 Inno Setup 6（只装一次，见 docs/RELEASE.md）。会做这些事（几分钟）：
#   1. 删掉 build\flutter_assets（不然调试版留下的 kernel_blob.bin，100 多 MB，会被打包进去）
#   2. flutter build windows --release --no-tree-shake-icons
#   3. 把 VC++ 运行库（3 个 dll）放进正式版文件夹：别的电脑没装运行库也能打开
#   4. 用 Inno Setup 做成安装包：build\release\Mosaic-Setup-<版本>.exe
# 双击安装包就能安装（装在 %LOCALAPPDATA%\Programs\Mosaic，不用管理员权限）。
# 装新版本时直接运行新的安装包，会覆盖升级，曲库、设置、歌单都还在。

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

# 找 Inno Setup 的编译器 ISCC.exe
function Find-Iscc {
  $cmd = Get-Command 'ISCC.exe' -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  $dirs = @(${env:ProgramFiles(x86)}, $env:ProgramFiles, (Join-Path $env:LOCALAPPDATA 'Programs'))
  foreach ($d in $dirs) {
    if (-not $d) { continue }
    $p = Join-Path $d 'Inno Setup 6\ISCC.exe'
    if (Test-Path $p) { return $p }
  }
  return $null
}

Set-Location $ProjectDir
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { Stop-WithError '找不到 flutter 命令。请先按 docs/SETUP.md 装好 Flutter。' }

$iscc = Find-Iscc
if (-not $iscc) {
  Stop-WithError ("还没装 Inno Setup 6。在 PowerShell 里运行：`n" +
    "      winget install --id JRSoftware.InnoSetup -e`n" +
    "    或者从 https://jrsoftware.org/isdl.php 下载安装，装好后重新运行这个脚本。")
}
Write-Ok "Inno Setup：$iscc"

$version, $build = Get-AppVersion
Write-Ok "版本：$version（编号 $build）"

Write-Step '1/4 准备：flutter pub get，删掉 build\flutter_assets'
Invoke-Flutter @('pub', 'get')
$sharedAssets = Join-Path $ProjectDir 'build\flutter_assets'
if (Test-Path $sharedAssets) { Remove-Item $sharedAssets -Recurse -Force }

Write-Step '2/4 编译 Windows 正式版（第一次会比较久）'
# --no-tree-shake-icons：脚本插件的界面库 rfw 在运行时生成图标，正式版不加这个编译不过（ADR-0015）
Invoke-Flutter @('build', 'windows', '--release', '--no-tree-shake-icons')
$releaseDir = Join-Path $ProjectDir 'build\windows\x64\runner\Release'
if (-not (Test-Path (Join-Path $releaseDir 'mosaic.exe'))) { Stop-WithError "没找到 $releaseDir\mosaic.exe" }
if (Test-Path (Join-Path $releaseDir 'data\flutter_assets\kernel_blob.bin')) {
  Stop-WithError '正式版里混进了调试版的 kernel_blob.bin（不应该出现）'
}

Write-Step '3/4 放进 VC++ 运行库'
foreach ($dll in @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll')) {
  $src = Join-Path $env:SystemRoot "System32\$dll"
  if (Test-Path $src) {
    Copy-Item $src $releaseDir -Force
    Write-Ok $dll
  } else {
    Write-Warn "这台电脑上没找到 $dll（只影响没装 VC++ 运行库的电脑）"
  }
}

Write-Step '4/4 做成安装包'
$outDir = Join-Path $ProjectDir 'build\release'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$isccArgs = @("/DAppVersion=$version", "/DBuildDir=$releaseDir", "/DOutputDir=$outDir")
if (Test-Path (Join-Path (Split-Path $iscc) 'Languages\ChineseSimplified.isl')) {
  $isccArgs += '/DUseChinese'
} else {
  Write-Warn '这个版本的 Inno Setup 没带简体中文，安装界面会是英文'
}
$isccArgs += (Join-Path $ProjectDir 'windows\installer\mosaic.iss')
& $iscc @isccArgs
if ($LASTEXITCODE -ne 0) { Stop-WithError 'Inno Setup 编译安装包失败了' }

$setup = Join-Path $outDir "Mosaic-Setup-$version.exe"
if (-not (Test-Path $setup)) { Stop-WithError "没找到 $setup" }
$size = '{0:N1} MB' -f ((Get-Item $setup).Length / 1MB)

Write-Host ''
Write-Host '================ 完成 ================' -ForegroundColor Cyan
Write-Host "安装包：$setup（$size）"
Write-Host '双击它就能安装；以后装新版本也是直接运行新的安装包。'
Write-Host '======================================' -ForegroundColor Cyan
Start-Process explorer.exe -ArgumentList "/select,`"$setup`""
