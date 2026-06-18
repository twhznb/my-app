# 随手记 APK 构建脚本
# 一键安装 Java + Android SDK + 编译 APK

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$AndroidDir = Join-Path $ProjectDir "android"

Write-Host "==============================" -ForegroundColor Cyan
Write-Host "  随手记 APK 构建工具" -ForegroundColor Cyan
Write-Host "==============================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Check Java
$javaOk = $false
if (Get-Command "java" -ErrorAction SilentlyContinue) {
    $ver = java -version 2>&1 | Select-String "version"
    Write-Host "✅ Java 已安装: $ver" -ForegroundColor Green
    $javaOk = $true
} elseif (Test-Path env:JAVA_HOME) {
    $javaPath = Join-Path $env:JAVA_HOME "bin\java.exe"
    if (Test-Path $javaPath) {
        Write-Host "✅ Java 已安装 (JAVA_HOME)" -ForegroundColor Green
        $javaOk = $true
    }
}

if (-not $javaOk) {
    Write-Host "📥 正在安装 Java JDK 17..." -ForegroundColor Yellow
    try {
        winget install EclipseAdoptium.Temurin.17.JDK --accept-source-agreements --accept-package-agreements
        Write-Host "✅ Java 安装完成" -ForegroundColor Green
    } catch {
        Write-Host "❌ winget 安装失败，请手动安装 JDK 17：" -ForegroundColor Red
        Write-Host "   https://adoptium.net/temurin/releases/?version=17" -ForegroundColor Yellow
        exit 1
    }
}

# Step 2: Check Android SDK
$androidHome = $env:ANDROID_HOME
if (-not $androidHome) { $androidHome = "$env:LOCALAPPDATA\Android\Sdk" }

if (-not (Test-Path (Join-Path $androidHome "platforms"))) {
    Write-Host "📥 正在安装 Android SDK..." -ForegroundColor Yellow
    
    # Download command-line tools
    $sdkTools = "$env:TEMP\cmdline-tools.zip"
    $sdkUrl = "https://dl.google.com/android/repository/commandlinetools-win-11076708_latest.zip"
    
    try {
        Invoke-WebRequest -Uri $sdkUrl -OutFile $sdkTools -UseBasicParsing
        New-Item -ItemType Directory -Force -Path "$androidHome\cmdline-tools\latest" | Out-Null
        Expand-Archive -Path $sdkTools -DestinationPath "$androidHome\cmdline-tools\temp" -Force
        Move-Item "$androidHome\cmdline-tools\temp\cmdline-tools\*" "$androidHome\cmdline-tools\latest\" -Force
        Remove-Item "$androidHome\cmdline-tools\temp" -Recurse -Force
        
        $sdkManager = "$androidHome\cmdline-tools\latest\bin\sdkmanager.bat"
        
        # Accept licenses and install required components
        & $sdkManager --licenses | Out-Null
        & $sdkManager "platform-tools" "platforms;android-35" "build-tools;35.0.0"
        
        [Environment]::SetEnvironmentVariable("ANDROID_HOME", $androidHome, "User")
        Write-Host "✅ Android SDK 安装完成" -ForegroundColor Green
    } catch {
        Write-Host "❌ SDK 下载失败，请手动安装 Android Studio：" -ForegroundColor Red
        Write-Host "   https://developer.android.com/studio" -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "✅ Android SDK 已安装" -ForegroundColor Green
}

# Set ANDROID_HOME for this session
$env:ANDROID_HOME = $androidHome

# Step 3: Install npm dependencies
Write-Host ""
Write-Host "📦 安装 npm 依赖..." -ForegroundColor Yellow
Set-Location $ProjectDir
npm install

# Step 4: Copy web app to Android
Write-Host ""
Write-Host "📋 同步 Web 应用到 Android..." -ForegroundColor Yellow
npx cap copy android

# Step 5: Build APK
Write-Host ""
Write-Host "🔨 编译 APK..." -ForegroundColor Yellow
Set-Location $AndroidDir
.\gradlew.bat assembleDebug

if ($LASTEXITCODE -eq 0) {
    $apkPath = "$AndroidDir\app\build\outputs\apk\debug\app-debug.apk"
    Write-Host ""
    Write-Host "==============================" -ForegroundColor Green
    Write-Host "  ✅ APK 编译成功！" -ForegroundColor Green
    Write-Host "==============================" -ForegroundColor Green
    Write-Host "  📍 $apkPath" -ForegroundColor Cyan
    Write-Host "  大小: $((Get-Item $apkPath).Length / 1MB) MB" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "💡 将 APK 传到手机安装即可使用" -ForegroundColor White
} else {
    Write-Host ""
    Write-Host "❌ 编译失败，请检查错误信息" -ForegroundColor Red
    exit 1
}
