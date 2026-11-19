# Mosaic：在 Windows 上一键安装 Flutter 3.50.0
#
# 用法（在 PowerShell 里运行这一行）：
#   powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\setup\install-flutter-windows.ps1
#
# 会做这些事：检查 Git 和开发者模式 → 选安装位置 → 下载 Flutter（可选国内镜像，支持断点续传）
#             → 校验文件 → 解压 → 加入 Path → 初始化 → 同意安卓许可 → 运行 flutter doctor
# 不需要管理员权限，只修改「当前用户」的环境变量。
# 中途失败了可以直接重新运行，已经完成的部分会跳过。

$ErrorActionPreference = 'Stop'

$FlutterVersion = '3.50.0'
$ExpectedSha256 = '35fb843409c80a1c69b64bbae1756bba437222f909622d83540e266e1759aab8'
$ExpectedSize   = 1868535132
$ArchivePath    = "flutter_infra_release/releases/stable/windows/flutter_windows_$FlutterVersion-stable.zip"
$OfficialBase   = 'https://storage.googleapis.com'
$MirrorBase     = 'https://storage.flutter-io.cn'
$ProjectDir     = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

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

# 把一个目录加到「用户」Path 最前面，保留原来的变量写法（比如 %USERPROFILE%）
function Add-ToUserPath([string]$Dir) {
  $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
  try {
    $raw = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $entries = @($raw.Split(';') | Where-Object { $_ -ne '' })
    if ($entries -contains $Dir) { return $false }
    $key.SetValue('Path', ((@($Dir) + $entries) -join ';'), [Microsoft.Win32.RegistryValueKind]::ExpandString)
  } finally {
    $key.Close()
  }
  # 设置再删除一个临时变量，让系统通知其他程序「环境变量变了」，新开的窗口就能认出新的 Path
  [Environment]::SetEnvironmentVariable('MOSAIC_SETUP_REFRESH', '1', 'User')
  [Environment]::SetEnvironmentVariable('MOSAIC_SETUP_REFRESH', $null, 'User')
  return $true
}

function Invoke-Main {
  Write-Host "Mosaic 开发环境：安装 Flutter $FlutterVersion" -ForegroundColor White

  # ---------------------------------------------------------------- 1
  Write-Step '1/8 检查 Git'
  if (Get-Command git -ErrorAction SilentlyContinue) {
    Write-Ok (git --version)
  } else {
    Stop-WithError '没找到 Git。请先从 https://git-scm.com/download/win 安装（一路默认下一步），装完重新运行这个脚本。'
  }

  $existing = Get-Command flutter -ErrorAction SilentlyContinue
  if ($existing) {
    Write-Warn "电脑上已经有一个 Flutter：$($existing.Source)"
    Write-Warn '两个版本可能会冲突。脚本会继续安装，最后请把这条提示一起发给 AI。'
  }

  # ---------------------------------------------------------------- 2
  Write-Step '2/8 检查开发者模式'
  $devMode = $false
  try {
    $value = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' `
      -Name AllowDevelopmentWithoutDevLicense -ErrorAction Stop
    $devMode = ($value.AllowDevelopmentWithoutDevLicense -eq 1)
  } catch {
    $devMode = $false
  }
  if ($devMode) {
    Write-Ok '开发者模式已打开'
  } else {
    Write-Warn '开发者模式还没打开。马上会弹出设置页面：打开「开发人员模式」，弹窗点「是」。'
    Start-Process 'ms-settings:developers'
    Read-Host '    打开之后，回到这个窗口按回车继续'
  }

  # ---------------------------------------------------------------- 3
  Write-Step '3/8 选择安装位置'
  Write-Host '    要求：路径里不要有空格和中文，不要放在 Program Files 或 OneDrive 里，也不要放在项目文件夹里。'
  $defaultDir = 'E:\dev'
  $answer = Read-Host "    装到哪个文件夹？直接回车 = $defaultDir"
  if ([string]::IsNullOrWhiteSpace($answer)) { $installDir = $defaultDir } else { $installDir = $answer.Trim().TrimEnd('\') }

  if ($installDir -match '\s') { Stop-WithError "路径里不能有空格：$installDir" }
  if ($installDir -match '[^\x00-\x7F]') { Stop-WithError "路径里不能有中文或其他非英文字符：$installDir" }
  if ($installDir -match 'Program Files|OneDrive') { Stop-WithError "不要装在 Program Files 或 OneDrive 里：$installDir" }

  $installDir = [System.IO.Path]::GetFullPath($installDir)
  $projectFull = [System.IO.Path]::GetFullPath($ProjectDir)
  if ($installDir.StartsWith($projectFull, [StringComparison]::OrdinalIgnoreCase)) {
    Stop-WithError "不要装在项目文件夹（$projectFull）里面。"
  }

  $flutterDir = Join-Path $installDir 'flutter'
  $flutterBin = Join-Path $flutterDir 'bin'
  $zipFile    = Join-Path $installDir "flutter_windows_$FlutterVersion-stable.zip"
  $skipInstall = $false

  if (Test-Path $flutterDir) {
    if (Test-Path (Join-Path $flutterBin 'flutter.bat')) {
      $answer = Read-Host "    $flutterDir 已经存在（可能是上次装好的）。跳过下载和解压，直接做后面的步骤？[Y/n]"
      if ($answer -match '^[nN]') { Stop-WithError '请换一个安装位置重新运行，或者先把情况告诉 AI。' }
      $skipInstall = $true
    } else {
      Stop-WithError "$flutterDir 已经存在，但里面不像完整的 Flutter。请先告诉 AI，不要直接删除。"
    }
  }
  New-Item -ItemType Directory -Force -Path $installDir | Out-Null
  Write-Ok "安装位置：$flutterDir"

  # ---------------------------------------------------------------- 4
  $useMirror = $false
  if (-not $skipInstall) {
    Write-Step "4/8 下载 Flutter $FlutterVersion（约 1.9 GB）"
    $answer = Read-Host '    使用国内镜像下载吗？在国内一般更快 [Y/n]'
    $useMirror = -not ($answer -match '^[nN]')
    if ($useMirror) { $base = $MirrorBase } else { $base = $OfficialBase }
    $url = "$base/$ArchivePath"

    if ((Test-Path $zipFile) -and ((Get-Item $zipFile).Length -gt $ExpectedSize)) {
      Write-Warn '上次留下的安装包比正常的大，说明已经损坏，删掉重新下载'
      Remove-Item $zipFile -Force
    }
    if ((Test-Path $zipFile) -and ((Get-Item $zipFile).Length -eq $ExpectedSize)) {
      Write-Ok '安装包上次已经下载完整，跳过下载'
    } else {
      Write-Host "    下载地址：$url"
      Write-Host '    中途断了没关系，重新运行脚本会接着下载。'
      if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
        & curl.exe -L --fail --retry 5 --retry-delay 3 -C - -o $zipFile $url
        if ($LASTEXITCODE -ne 0) {
          Stop-WithError "下载失败（curl 退出码 $LASTEXITCODE）。重新运行脚本会接着下载；也可以换另一个下载源试试。"
        }
      } else {
        Start-BitsTransfer -Source $url -Destination $zipFile
      }
      Write-Ok '下载完成'
    }

    # -------------------------------------------------------------- 5
    Write-Step '5/8 校验文件是否完整（大约需要半分钟）'
    $hash = (Get-FileHash -Path $zipFile -Algorithm SHA256).Hash.ToLower()
    if ($hash -ne $ExpectedSha256) {
      Remove-Item $zipFile -Force
      Stop-WithError '文件校验不通过（下载的文件不完整或者损坏了），已经删掉。请重新运行脚本下载。'
    }
    Write-Ok '校验通过，和官方发布的文件完全一致'

    # -------------------------------------------------------------- 6
    Write-Step '6/8 解压（文件很多，需要几分钟，请耐心等待）'
    $tmpDir = Join-Path $installDir '.flutter-extracting'
    if (Test-Path $tmpDir) { Remove-Item $tmpDir -Recurse -Force }
    New-Item -ItemType Directory -Path $tmpDir | Out-Null
    if (Get-Command tar.exe -ErrorAction SilentlyContinue) {
      & tar.exe -xf $zipFile -C $tmpDir
      if ($LASTEXITCODE -ne 0) { Stop-WithError "解压失败（tar 退出码 $LASTEXITCODE）" }
    } else {
      Expand-Archive -Path $zipFile -DestinationPath $tmpDir
    }
    Move-Item -Path (Join-Path $tmpDir 'flutter') -Destination $flutterDir
    Remove-Item $tmpDir -Recurse -Force
    Remove-Item $zipFile -Force
    Write-Ok "已解压到 $flutterDir（安装包已删除，腾出 1.9 GB 空间）"
  } else {
    Write-Step '4-6/8 已经装好，跳过下载、校验和解压'
  }

  # ---------------------------------------------------------------- 7
  Write-Step '7/8 配置环境变量并初始化 Flutter'
  if (Add-ToUserPath $flutterBin) { Write-Ok "已把 $flutterBin 加入用户 Path" } else { Write-Ok 'Path 里已经有它了' }
  $env:Path = "$flutterBin;$env:Path"

  if ($useMirror) {
    [Environment]::SetEnvironmentVariable('PUB_HOSTED_URL', 'https://pub.flutter-io.cn', 'User')
    [Environment]::SetEnvironmentVariable('FLUTTER_STORAGE_BASE_URL', 'https://storage.flutter-io.cn', 'User')
    $env:PUB_HOSTED_URL = 'https://pub.flutter-io.cn'
    $env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
    Write-Ok '已设置国内镜像（PUB_HOSTED_URL、FLUTTER_STORAGE_BASE_URL），以后下载依赖也走镜像'
  }

  Write-Host '    第一次运行 Flutter 会做初始化，可能要一两分钟……'
  & flutter config --no-analytics | Out-Null
  & dart --disable-analytics | Out-Null
  & flutter --version
  if ($LASTEXITCODE -ne 0) { Stop-WithError 'Flutter 运行失败。' }

  # ---------------------------------------------------------------- 8
  Write-Step '8/8 同意安卓 SDK 许可'
  if ($env:ANDROID_HOME) { $sdkRoot = $env:ANDROID_HOME } else { $sdkRoot = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
  $cmdlineTools = Join-Path $sdkRoot 'cmdline-tools'
  if (Test-Path $cmdlineTools) {
    Write-Host '    接下来会问你是否同意几份许可协议：看到提问就输入 y，然后回车。'
    & flutter doctor --android-licenses
  } else {
    Write-Warn "没找到 Android SDK Command-line Tools（$cmdlineTools）。"
    Write-Host '    请在 Android Studio 里：欢迎页 More Actions → SDK Manager → SDK Tools 标签页'
    Write-Host '    → 勾选 Android SDK Command-line Tools (latest) → Apply'
    Write-Host '    装好后，新开一个 PowerShell 运行：flutter doctor --android-licenses'
  }

  # ---------------------------------------------------------------- 检查
  Write-Step '最后检查：flutter doctor'
  & flutter doctor
  Write-Host ''
  Write-Host '完成！请把上面 flutter doctor 的输出完整复制给 AI。' -ForegroundColor Green
  Write-Host '以后要用 flutter 命令时，请新开一个 PowerShell 窗口（旧窗口还不认识新的 Path）。'
  Read-Host '按回车键关闭'
}

try {
  Invoke-Main
} catch {
  Stop-WithError $_.Exception.Message
}
