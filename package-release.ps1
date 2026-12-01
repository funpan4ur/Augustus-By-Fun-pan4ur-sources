param(
    [string]$Version = 'b4.23.5',
    [switch]$NoRuntime,
    [string]$RuntimeZip = '',
    [switch]$NoZip
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = $PSScriptRoot
if ([string]::IsNullOrEmpty($root)) { $root = Split-Path -Parent $MyInvocation.MyCommand.Path }

$distRoot = Join-Path $root 'dist'
$pkg      = Join-Path $distRoot 'Augustus Pasta'
$jar      = Join-Path $root 'build\libs\OpenAugustus-Plus.jar'

Write-Host ''
Write-Host '==== Augustus Pasta :: release packaging ====' -ForegroundColor Magenta
Write-Host "Version : $Version"
Write-Host "Output  : $pkg"
Write-Host ''

if (-not (Test-Path -LiteralPath $jar)) {
    throw "Client jar not found: $jar`nBuild it first with:  gradlew.bat build"
}

# ---- fresh package, but keep an already extracted runtime ----------------
if (Test-Path -LiteralPath $pkg) {
    Get-ChildItem -LiteralPath $pkg -Force |
        Where-Object { $_.Name -ne 'runtime' } |
        Remove-Item -Recurse -Force
} else {
    New-Item -ItemType Directory -Path $pkg -Force | Out-Null
}
$clientDir = Join-Path $pkg 'client'
$dataDir   = Join-Path $pkg 'Augustus By Fun pan4ur'
New-Item -ItemType Directory -Path $clientDir -Force | Out-Null
New-Item -ItemType Directory -Path $dataDir   -Force | Out-Null

# ---- launcher art cache (generate once if missing) -----------------------
$bgCache = Join-Path $root 'launcher-bg-v1.png'
$uiCache = Join-Path $root 'launcher-ui-v1.png'
if (-not (Test-Path $bgCache) -or -not (Test-Path $uiCache)) {
    Write-Host 'Generating launcher art cache...' -ForegroundColor DarkGray
    $ps1 = Join-Path $root 'AugustusPasta.ps1'
    Start-Process -FilePath 'powershell.exe' `
        -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', ('"' + $ps1 + '"'), '-Preview') `
        -Wait -WindowStyle Hidden | Out-Null
}

# ---- copy the launcher itself -------------------------------------------
$files = @(
    'AugustusPasta.ps1',
    'AugustusPasta.vbs',
    'AugustusPasta.bat',
    'launcher-icon.png',
    'launcher-icon.ico',
    'launcher-bg-v1.png',
    'launcher-ui-v1.png'
)
foreach ($f in $files) {
    $src = Join-Path $root $f
    if (-not (Test-Path -LiteralPath $src)) {
        throw "Required launcher file is missing: $f"
    }
    Copy-Item -LiteralPath $src -Destination (Join-Path $pkg $f) -Force
    Write-Host ("  + " + $f)
}

Copy-Item -LiteralPath $jar -Destination (Join-Path $clientDir 'OpenAugustus-Plus.jar') -Force
$jarMb = [Math]::Round((Get-Item -LiteralPath $jar).Length / 1MB, 1)
Write-Host ("  + client\OpenAugustus-Plus.jar  ($jarMb MB)")

$dataReadmeText = @"
Augustus By Fun pan4ur
======================

Эта папка - рабочая папка клиента Augustus Pasta.
Здесь хранятся все данные чита:

  augustus\      конфиги, настройки, косметика, шейдеры, звуки
  logs\          логи Minecraft (latest.log и архивы)
  ViaVersion\    конфиги ViaVersion / ViaBackwards / ViaRewind

Лаунчер запускает Java с этой папкой как рабочей,
поэтому все новые конфиги, настройки и логи появляются здесь.

Не удаляйте эту папку, если хотите сохранить настройки.
Миры, ресурспаки и assets по-прежнему в %APPDATA%\.minecraft.

----------------------------------------------------------------

This is the working directory of the Augustus Pasta client.
All cheat data lives here:

  augustus\      configs, settings, cosmetics, shaders, sounds
  logs\          Minecraft logs (latest.log and archives)
  ViaVersion\    ViaVersion configuration files

Worlds, resource packs and assets still use %APPDATA%\.minecraft.
"@
[IO.File]::WriteAllText(
    (Join-Path $dataDir 'README.txt'),
    ($dataReadmeText -replace "`r?`n", "`r`n"),
    (New-Object System.Text.UTF8Encoding($true))
)

# ---- bundled Java 8 runtime --------------------------------------------
$runtimeDir = Join-Path $pkg 'runtime'
$javaExe    = Join-Path $runtimeDir 'bin\java.exe'

if ($NoRuntime) {
    Write-Host '  - bundled runtime skipped (-NoRuntime)' -ForegroundColor DarkYellow
} elseif (Test-Path -LiteralPath $javaExe) {
    Write-Host '  = runtime already present, reusing'
} else {
    $zipPath = $RuntimeZip
    if ([string]::IsNullOrWhiteSpace($zipPath)) {
        $zipPath = Join-Path $env:TEMP 'augustus-temurin8-jre.zip'
        if (-not (Test-Path -LiteralPath $zipPath)) {
            $url = 'https://api.adoptium.net/v3/binary/latest/8/ga/windows/x64/jre/hotspot/normal/eclipse'
            Write-Host 'Downloading Eclipse Temurin 8 JRE (about 40 MB)...' -ForegroundColor DarkGray
            Invoke-WebRequest -Uri $url -OutFile $zipPath -UseBasicParsing
        }
    }
    if (-not (Test-Path -LiteralPath $zipPath)) {
        throw "Runtime archive not found: $zipPath"
    }

    Write-Host 'Extracting runtime...' -ForegroundColor DarkGray
    $tmp = Join-Path $env:TEMP ('augustus-runtime-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    try {
        Expand-Archive -LiteralPath $zipPath -DestinationPath $tmp -Force
        $src = $tmp
        $inner = Get-ChildItem -LiteralPath $tmp -Directory | Select-Object -First 1
        if ($inner -and (Test-Path -LiteralPath (Join-Path $inner.FullName 'bin\java.exe'))) {
            $src = $inner.FullName
        }
        New-Item -ItemType Directory -Path $runtimeDir -Force | Out-Null
        Copy-Item -Path (Join-Path $src '*') -Destination $runtimeDir -Recurse -Force
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    if (-not (Test-Path -LiteralPath $javaExe)) {
        throw 'Runtime extraction failed: bin\java.exe not found.'
    }
    Write-Host '  + runtime\  (Temurin 8 JRE)'
}

# ---- package README -----------------------------------------------------
$readme = @"
AUGUSTUS PASTA  //  $Version
================================================================

КАК ЗАПУСТИТЬ
  1. Распакуйте архив в любую папку, например D:\Games\Augustus Pasta.
     Запускать прямо из ZIP-архива нельзя.
  2. Двойной клик по  AugustusPasta.vbs   (запасной вариант: AugustusPasta.bat).
  3. В лаунчере нажмите  LAUNCH CLIENT.

Java 8 уже лежит внутри папки runtime - ставить её отдельно не нужно.
Если лаунчер пишет, что Java не найдена, нажмите кнопку GET JAVA 8.

Ассеты игры берутся из %APPDATA%\.minecraft. Если клиент не стартует
из-за ассетов, один раз запустите ванильный Minecraft 1.8.9 через
официальный лаунчер - больше ничего настраивать не нужно.

ЧТО ГДЕ ЛЕЖИТ
  runtime\                       встроенная Java 8 (Eclipse Temurin)
  client\OpenAugustus-Plus.jar   сам клиент
  Augustus By Fun pan4ur\        конфиги Augustusa, логи, ViaVersion
  launcher-*.png                 оформление лаунчера (кэш картинок)

Миры, ресурспаки и настройки Minecraft по-прежнему хранятся
в %APPDATA%\.minecraft - их не трогаем.

ЛАУНЧЕР УМЕЕТ
  LAUNCH CLIENT      запустить игру
  GET JAVA 8         открыть страницу загрузки Java 8
  OPEN GAME FOLDER   открыть %APPDATA%\.minecraft
  OPEN CLIENT DATA   открыть папку Augustus By Fun pan4ur
  OPEN JAR FOLDER    открыть папку с client\OpenAugustus-Plus.jar
  EXIT LAUNCHER      закрыть лаунчер, игра продолжит работать

Если Windows SmartScreen предупреждает о неизвестном файле:
нажмите "Подробнее" -> "Выполнить в любом случае".
Лаунчер не подписан сертификатом, это нормально.

----------------------------------------------------------------

HOW TO RUN
  1. Extract the archive into any folder (never run it inside the ZIP).
  2. Double-click  AugustusPasta.vbs   (or AugustusPasta.bat).
  3. Press  LAUNCH CLIENT.

Java 8 is bundled in the runtime folder - nothing to install.
If Java is still not found, press the GET JAVA 8 button.

Game assets come from %APPDATA%\.minecraft. If the client refuses to start
because of missing assets, run vanilla Minecraft 1.8.9 once through the
official launcher - nothing else needs setting up.

Client data (configs, logs, ViaVersion) lives in
"Augustus By Fun pan4ur". Minecraft worlds and options stay
in %APPDATA%\.minecraft.

SmartScreen may warn about an unsigned file: More info -> Run anyway.
"@

[IO.File]::WriteAllText(
    (Join-Path $pkg 'README.txt'),
    ($readme -replace "`r?`n", "`r`n"),
    (New-Object System.Text.UTF8Encoding($true))
)

# ---- zip ---------------------------------------------------------------
if ($NoZip) {
    Write-Host ''
    Write-Host 'Package folder is ready (zip skipped).' -ForegroundColor Green
    Write-Host $pkg
    exit 0
}

$zipOut = Join-Path $distRoot ('AugustusPasta-' + $Version + '-win64.zip')
if (Test-Path -LiteralPath $zipOut) { Remove-Item -LiteralPath $zipOut -Force }

Write-Host ''
Write-Host 'Compressing package (this can take a minute)...' -ForegroundColor DarkGray
[IO.Compression.ZipFile]::CreateFromDirectory(
    $pkg,
    $zipOut,
    [IO.Compression.CompressionLevel]::Optimal,
    $true
)

$zipMb = [Math]::Round((Get-Item -LiteralPath $zipOut).Length / 1MB, 1)
Write-Host ''
Write-Host ('DONE  ->  ' + $zipOut) -ForegroundColor Green
Write-Host ("Archive size: $zipMb MB") -ForegroundColor Green
Write-Host ''
Write-Host 'Upload this ZIP as a GitHub Release asset:' -ForegroundColor Cyan
Write-Host ("  gh release create " + $Version + " `"" + $zipOut + "`" --title `"Augustus Pasta " + $Version + "`" --notes `"Launcher + client + Java 8`"") -ForegroundColor DarkGray
Write-Host ''
