# Mosaic：性能基线一键测量（P1-12），在 Windows 上运行
#
# 用法（在 PowerShell 里运行这一行；手机用 USB 连着、屏幕解锁，就会顺便测手机）：
#   powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\perf\measure-baseline.ps1
#
# 会做这些事（全程大约 10–20 分钟，期间 App 会自己打开、关闭几次，不用管它）：
#   1. 冷启动：用 profile 版启动 3 次，记下「从引擎启动到第一帧画出来」的时间，取中间值
#   2. 安装包体积：编译正式版（Windows 文件夹、安卓 arm64 APK），算大小
#   3. 空闲内存：打开正式版，停在首页 20 秒后读内存，然后关掉
# 结果显示在最后，并保存到 build\perf-baseline.txt。把结果整段复制给 AI 就行。
# 掉帧要靠眼睛看，不在这个脚本里（步骤见 docs/PROGRESS.md）。

param(
  [int]$Runs = 3,
  [int]$IdleSeconds = 20
)

$ErrorActionPreference = 'Stop'
$ProjectDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
# 正式版的 ID；profile 版（测冷启动用）是开发版的 ID，装在手机上是另一个 App「Mosaic Dev」（ADR-0012）
$PackageId  = 'com.mosaic.mosaic'
$DevPackageId = 'com.mosaic.mosaic.dev'
$Results    = New-Object System.Collections.Generic.List[string]

function Write-Step([string]$Text) { Write-Host ''; Write-Host "==> $Text" -ForegroundColor Cyan }
function Write-Ok([string]$Text)   { Write-Host "    [OK] $Text" -ForegroundColor Green }
function Write-Warn([string]$Text) { Write-Host "    [!] $Text" -ForegroundColor Yellow }
function Add-Result([string]$Text) { $Results.Add($Text); Write-Ok $Text }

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

function Get-Median([double[]]$Values) {
  $sorted = @($Values | Sort-Object)
  $n = $sorted.Count
  if ($n -eq 0) { return 0 }
  if ($n % 2 -eq 1) { return $sorted[[int][math]::Floor($n / 2)] }
  return ($sorted[$n / 2 - 1] + $sorted[$n / 2]) / 2
}

function Format-MB([double]$Bytes) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }

# 关掉 App：flutter run --trace-startup 测完后不会自己关（Windows 上），下一次就不是冷启动了
function Stop-App([string]$DeviceId, [string]$Package = $PackageId) {
  if ($DeviceId -eq 'windows') {
    Get-Process -Name 'mosaic' -ErrorAction SilentlyContinue | Stop-Process -Force
  } elseif ($script:Adb) {
    & $script:Adb -s $DeviceId shell am force-stop $Package | Out-Null
  }
  Start-Sleep -Seconds 2
}

# 用 profile 版启动 $Runs 次，每次读 build\start_up_info.json 里的首帧时间（毫秒）
function Measure-Startup([string]$DeviceId, [string]$Label) {
  $infoFile = Join-Path $ProjectDir 'build\start_up_info.json'
  $times = @()
  for ($i = 1; $i -le $Runs; $i++) {
    Write-Host "    第 $i / $Runs 次（App 会打开再自动关掉）..."
    if (Test-Path $infoFile) { Remove-Item $infoFile -Force }
    Stop-App $DeviceId $DevPackageId
    & flutter run --profile --trace-startup -d $DeviceId | Out-Host
    Stop-App $DeviceId $DevPackageId
    if (-not (Test-Path $infoFile)) {
      Write-Warn "第 $i 次没拿到启动数据，跳过"
      continue
    }
    $info = Get-Content $infoFile -Raw | ConvertFrom-Json
    if ($null -eq $info.timeToFirstFrameRasterizedMicros) {
      Write-Warn "第 $i 次的数据里没有首帧时间，跳过"
      continue
    }
    $ms = [math]::Round($info.timeToFirstFrameRasterizedMicros / 1000)
    Write-Host "    第 $i 次：$ms ms"
    $times += $ms
  }
  if ($times.Count -eq 0) {
    Add-Result "$Label 冷启动：没测出来"
  } else {
    Add-Result ("$Label 冷启动（引擎启动到首帧画出，中间值）：{0} ms（每次：{1}）" -f (Get-Median $times), ($times -join ' / '))
  }
}

# 找连着的安卓手机：返回设备 id，没有就返回 $null
function Find-AndroidDevice {
  # Windows PowerShell 5.1 里，Stop 模式下外部命令往 stderr 写字会被当成错误，这里放宽
  $ErrorActionPreference = 'Continue'
  $text = & flutter devices --machine | Out-String
  $start = $text.IndexOf('[')
  $end = $text.LastIndexOf(']')
  if ($start -lt 0 -or $end -le $start) { return $null }
  try { $devices = $text.Substring($start, $end - $start + 1) | ConvertFrom-Json } catch { return $null }
  foreach ($d in @($devices)) {
    if ([string]$d.targetPlatform -like 'android*') { return [string]$d.id }
  }
  return $null
}

# 从 android\local.properties 找到 Android SDK 里的 adb（不用 Path 里那个旧的）
function Find-Adb {
  $props = Join-Path $ProjectDir 'android\local.properties'
  if (Test-Path $props) {
    foreach ($line in Get-Content $props) {
      if ($line -match '^sdk\.dir=(.+)$') {
        $sdk = $Matches[1] -replace '\\\\', '\' -replace '\\:', ':'
        $adb = Join-Path $sdk 'platform-tools\adb.exe'
        if (Test-Path $adb) { return $adb }
      }
    }
  }
  $cmd = Get-Command adb -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  return $null
}

Set-Location $ProjectDir
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { Stop-WithError '找不到 flutter 命令。请先按 docs/SETUP.md 装好 Flutter。' }

Write-Step '准备：flutter pub get'
Invoke-Flutter @('pub', 'get')

$android = Find-AndroidDevice
$script:Adb = Find-Adb
if ($android) { Write-Ok "找到安卓手机：$android" } else { Write-Warn '没找到安卓手机（没连、没开 USB 调试或屏幕锁着），这次只测 Windows' }

# ---------- 1. 冷启动 ----------
Write-Step "1/3 冷启动：Windows（profile 版，启动 $Runs 次）"
Measure-Startup 'windows' 'Windows'
if ($android) {
  Write-Step "1/3 冷启动：安卓（profile 版，启动 $Runs 次；手机屏幕保持亮着）"
  Measure-Startup $android '安卓'
}

# ---------- 2. 安装包体积 ----------
Write-Step '2/3 安装包体积：编译 Windows 正式版'
# 各种模式共用 build\flutter_assets。调试版在里面留下的 kernel_blob.bin（100 多 MB）
# 不会被正式版删掉，会被一起拷进 Release 文件夹，所以先把这个文件夹删掉（编译时会重新生成）
$sharedAssets = Join-Path $ProjectDir 'build\flutter_assets'
if (Test-Path $sharedAssets) { Remove-Item $sharedAssets -Recurse -Force }
# 和 tools\release\build-windows.ps1 编得一样
# --no-tree-shake-icons：脚本插件的界面库 rfw 在运行时生成图标，正式版不加这个编译不过（ADR-0015）
Invoke-Flutter @('build', 'windows', '--release', '--no-tree-shake-icons')
$winDir = Join-Path $ProjectDir 'build\windows\x64\runner\Release'
$winExe = Join-Path $winDir 'mosaic.exe'
if (-not (Test-Path $winExe)) { Stop-WithError "编译完了但没找到 $winExe" }
if (Test-Path (Join-Path $winDir 'data\flutter_assets\kernel_blob.bin')) {
  Write-Warn 'Release 文件夹里还有调试版的 kernel_blob.bin，体积不准，请告诉 AI'
}
$winBytes = (Get-ChildItem $winDir -Recurse -File | Measure-Object -Property Length -Sum).Sum
Add-Result ("Windows 正式版文件夹：{0}（build\windows\x64\runner\Release）" -f (Format-MB $winBytes))

$apk = $null
# 和 tools\release\build-android.ps1 编得一样（只编 arm64、不拆分）：拆分的 APK 版本编号会加 2000，
# 装到手机上以后，正常编出来的新版本反而成了「降级」，装不上
Write-Step '2/3 安装包体积：编译安卓正式版 APK（arm64）'
& flutter build apk --release --target-platform android-arm64 --no-tree-shake-icons | Out-Host
if ($LASTEXITCODE -ne 0) {
  Write-Warn '安卓编译失败了，跳过安卓的体积和内存。还没生成签名文件的话，先按 docs/RELEASE.md 生成；否则把上面的报错复制给 AI'
  $Results.Add('安卓 APK：编译失败')
} else {
  $apk = Join-Path $ProjectDir 'build\app\outputs\flutter-apk\app-release.apk'
  if (Test-Path $apk) {
    Add-Result ("安卓 APK（arm64）：{0}" -f (Format-MB (Get-Item $apk).Length))
  } else {
    Write-Warn "没找到 $apk"
    $apk = $null
  }
}

# ---------- 3. 空闲内存 ----------
Write-Step "3/3 空闲内存：打开 Windows 正式版，停在首页 $IdleSeconds 秒"
Stop-App 'windows'
$proc = Start-Process -FilePath $winExe -PassThru
Start-Sleep -Seconds $IdleSeconds
$proc.Refresh()
if ($proc.HasExited) {
  Write-Warn 'App 自己退出了，没测到内存'
  $Results.Add('Windows 空闲内存：没测出来（App 退出了）')
} else {
  Add-Result ("Windows 空闲内存：工作集 {0}，专用内存 {1}" -f (Format-MB $proc.WorkingSet64), (Format-MB $proc.PrivateMemorySize64))
  $null = $proc.CloseMainWindow()
  Start-Sleep -Seconds 3
  if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
}

if ($android -and $apk) {
  $adb = $script:Adb
  if (-not $adb) {
    Write-Warn '找不到 adb，跳过安卓内存'
  } else {
    Write-Step "3/3 空闲内存：在手机上装正式版并打开，停 $IdleSeconds 秒"
    & $adb -s $android install -r $apk | Out-Host
    & $adb -s $android shell am force-stop $PackageId | Out-Null
    & $adb -s $android shell am start -n "$PackageId/.MainActivity" | Out-Host
    Start-Sleep -Seconds $IdleSeconds
    $mem = & $adb -s $android shell dumpsys meminfo $PackageId | Out-String
    $pss = $null
    if ($mem -match 'TOTAL PSS:\s+(\d+)') { $pss = [double]$Matches[1] }
    elseif ($mem -match '(?m)^\s*TOTAL\s+(\d+)') { $pss = [double]$Matches[1] }
    if ($pss) {
      Add-Result ("安卓空闲内存（PSS）：{0}" -f (Format-MB ($pss * 1KB)))
    } else {
      Write-Warn '没读到安卓内存'
      $Results.Add('安卓空闲内存：没测出来')
    }
    & $adb -s $android shell am force-stop $PackageId | Out-Null
    Write-Warn '手机上的正式版「Mosaic」已经换成这次编译的版本（数据还在）；开发版「Mosaic Dev」不受影响'
  }
}

# ---------- 结果 ----------
$header = @(
  "Mosaic 性能基线  $(Get-Date -Format 'yyyy-MM-dd HH:mm')",
  "电脑：$((Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim())，内存 $([math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)) GB",
  "提交：$(& git -C $ProjectDir rev-parse --short HEAD)"
)
if ($android) { $header += "手机：$android" }
$all = $header + '' + $Results
$outFile = Join-Path $ProjectDir 'build\perf-baseline.txt'
Set-Content -Path $outFile -Value $all -Encoding UTF8

Write-Host ''
Write-Host '================ 结果（整段复制给 AI） ================' -ForegroundColor Cyan
$all | ForEach-Object { Write-Host $_ }
Write-Host '=======================================================' -ForegroundColor Cyan
Write-Host "（也保存在 $outFile）"
Read-Host '按回车键关闭'
