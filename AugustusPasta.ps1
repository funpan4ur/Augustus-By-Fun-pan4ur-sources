param(
    [switch]$SmokeTest
)

$ErrorActionPreference = 'Stop'

$script:Version   = 'b4.23.5'
$script:AppRoot   = $PSScriptRoot
if ([string]::IsNullOrEmpty($script:AppRoot)) {
    $script:AppRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
}

$script:DataDir     = Join-Path $script:AppRoot 'Augustus By Fun pan4ur'
$script:Gradle      = Join-Path $script:AppRoot 'gradlew.bat'
$script:BuildBat    = Join-Path $script:AppRoot 'build-client.bat'
$script:BundledJava = Join-Path $script:AppRoot 'runtime\bin\java.exe'

# No gradlew.bat means this is a released launcher, not a source checkout.
$script:Portable = -not [IO.File]::Exists($script:Gradle)

$script:JarCandidates = @(
    (Join-Path $script:AppRoot 'client\OpenAugustus-Plus.jar'),
    (Join-Path $script:AppRoot 'OpenAugustus-Plus.jar'),
    (Join-Path $script:AppRoot 'build\libs\OpenAugustus-Plus.jar')
)

$script:JarPath     = $script:JarCandidates[0]
$script:JavaExe     = $null
$script:GameProcess = $null
$script:Notice      = $null
$script:JarExists   = $false
$script:JarMb       = 0
$script:Running     = $false
$script:LogTime     = ''

# ============================================================
#  Java detection
# ============================================================
function Test-Java8([string]$exe) {
    try {
        $psi = [Diagnostics.ProcessStartInfo]::new()
        $psi.FileName = $exe
        $psi.Arguments = '-version'
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardError = $true
        $psi.RedirectStandardOutput = $true
        $p = [Diagnostics.Process]::Start($psi)
        $err = $p.StandardError.ReadToEnd()
        $out = $p.StandardOutput.ReadToEnd()
        [void]$p.WaitForExit(6000)
        $text = $out + "`n" + $err
        return ($text -match 'version "1\.8')
    } catch {
        return $false
    }
}

function Find-Java8 {
    # Runtime bundled with the release always wins over anything installed.
    if ([IO.File]::Exists($script:BundledJava) -and (Test-Java8 $script:BundledJava)) {
        return $script:BundledJava
    }

    $list = New-Object System.Collections.Generic.List[string]
    $add = {
        param([string]$p)
        if (-not [string]::IsNullOrWhiteSpace($p)) { $list.Add($p) }
    }

    if ($env:JAVA8_HOME) { & $add (Join-Path $env:JAVA8_HOME 'bin\java.exe') }
    if ($env:JAVA_HOME)  { & $add (Join-Path $env:JAVA_HOME 'bin\java.exe') }

    $bases = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $script:AppRoot)
    foreach ($base in $bases) {
        if ([string]::IsNullOrWhiteSpace($base)) { continue }
        foreach ($n in @('jre-1.8', 'jdk-1.8', 'jdk1.8.0', 'jre1.8.0', 'jre1.8.0_451')) {
            & $add (Join-Path $base ($n + '\bin\java.exe'))
        }
    }

    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ([string]::IsNullOrWhiteSpace($base)) { continue }
        $javaRoot = Join-Path $base 'Java'
        if ([IO.Directory]::Exists($javaRoot)) {
            foreach ($d in [IO.Directory]::GetDirectories($javaRoot)) {
                $leaf = Split-Path -Leaf $d
                if ($leaf -match '1\.8') { & $add (Join-Path $d 'bin\java.exe') }
            }
        }
    }

    $regKeys = @(
        'HKLM:\SOFTWARE\JavaSoft\Java Runtime Environment\1.8',
        'HKLM:\SOFTWARE\JavaSoft\Java Development Kit\1.8',
        'HKLM:\SOFTWARE\WOW6432Node\JavaSoft\Java Runtime Environment\1.8',
        'HKLM:\SOFTWARE\WOW6432Node\JavaSoft\Java Development Kit\1.8'
    )
    foreach ($k in $regKeys) {
        try {
            $home = (Get-ItemProperty -Path $k -Name JavaHome -ErrorAction Stop).JavaHome
            if ($home) { & $add (Join-Path $home 'bin\java.exe') }
        } catch { }
    }

    try {
        $whereOut = & where.exe java 2>$null
        foreach ($line in $whereOut) {
            if ($line -and $line.Trim().Length -gt 0) { & $add $line.Trim() }
        }
    } catch { }

    $seen = @{}
    foreach ($c in $list) {
        if ([string]::IsNullOrWhiteSpace($c)) { continue }
        try { $full = [IO.Path]::GetFullPath($c) } catch { continue }
        if ($seen.ContainsKey($full)) { continue }
        $seen[$full] = $true
        if (-not [IO.File]::Exists($full)) { continue }
        if (Test-Java8 $full) { return $full }
    }
    return $null
}

# ============================================================
#  State
# ============================================================
function Shorten-Path([string]$p, [int]$max) {
    if ([string]::IsNullOrEmpty($p)) { return '' }
    if ($p.Length -le $max) { return $p }
    if ($max -le 6) { return $p }
    return '...' + $p.Substring($p.Length - ($max - 3))
}

function Update-State {
    $script:JarPath = $script:JarCandidates[0]
    if (-not $script:Portable) { $script:JarPath = $script:JarCandidates[2] }
    foreach ($cand in $script:JarCandidates) {
        if ([IO.File]::Exists($cand)) { $script:JarPath = $cand; break }
    }

    $script:JarExists = [IO.File]::Exists($script:JarPath)
    if ($script:JarExists) {
        $script:JarMb = [int][Math]::Round(([IO.FileInfo]::new($script:JarPath)).Length / 1MB)
    } else {
        $script:JarMb = 0
    }

    $script:Running = ($null -ne $script:GameProcess -and -not $script:GameProcess.HasExited)

    $script:LogTime = ''
    $latest = Join-Path $script:DataDir 'logs\latest.log'
    if ([IO.File]::Exists($latest)) {
        $script:LogTime = ([IO.FileInfo]::new($latest)).LastWriteTime.ToString('dd.MM  HH:mm')
    }
}

function Set-Notice([string]$text, [string]$color) {
    $script:Notice = @{ Text = $text; Color = $color }
}

# ============================================================
#  Screen
# ============================================================
function Get-Menu {
    if ($script:Portable) {
        return @(
            @{ Key = '1'; Id = 'launch';    Label = 'LAUNCH CLIENT';    Hint = 'start the game' },
            @{ Key = '2'; Id = 'mc';        Label = 'OPEN GAME FOLDER'; Hint = '%APPDATA%\.minecraft' },
            @{ Key = '3'; Id = 'data';      Label = 'OPEN CLIENT DATA'; Hint = 'configs, settings, logs' },
            @{ Key = '4'; Id = 'jars';      Label = 'OPEN JAR FOLDER';  Hint = 'client\OpenAugustus-Plus.jar' },
            @{ Key = '5'; Id = 'java';      Label = 'GET JAVA 8';      Hint = 'download Temurin 8' },
            @{ Key = '6'; Id = 'exit';      Label = 'EXIT';             Hint = 'close the launcher' }
        )
    }
    return @(
        @{ Key = '1'; Id = 'launch';    Label = 'LAUNCH CLIENT';    Hint = 'run the built jar' },
        @{ Key = '2'; Id = 'rebuild';   Label = 'REBUILD CLIENT';   Hint = 'build-client.bat' },
        @{ Key = '3'; Id = 'runclient'; Label = 'GRADLE RUNCLIENT'; Hint = 'gradlew.bat runClient' },
        @{ Key = '4'; Id = 'data';      Label = 'OPEN CLIENT DATA'; Hint = 'configs, settings, logs' },
        @{ Key = '5'; Id = 'jars';      Label = 'OPEN JAR FOLDER';  Hint = 'build\libs' },
        @{ Key = '6'; Id = 'mc';        Label = 'OPEN GAME FOLDER'; Hint = '%APPDATA%\.minecraft' },
        @{ Key = '7'; Id = 'java';      Label = 'GET JAVA 8';      Hint = 'download Temurin 8' },
        @{ Key = '8'; Id = 'exit';      Label = 'EXIT';             Hint = 'close the launcher' }
    )
}

function Write-Row([string]$label, [string]$value, [string]$color) {
    Write-Host ('   ' + $label.PadRight(9)) -ForegroundColor DarkGray -NoNewline
    Write-Host $value -ForegroundColor $color
}

function Draw-Screen {
    try { Clear-Host } catch { }

    Write-Host ''
    Write-Host '   ================================================================' -ForegroundColor DarkMagenta
    Write-Host '     A U G U S T U S   P A S T A' -ForegroundColor Magenta
    Write-Host ('     private edition  //  ' + $script:Version) -ForegroundColor DarkGray
    Write-Host '   ================================================================' -ForegroundColor DarkMagenta
    Write-Host ''

    if ($script:JavaExe) {
        if ($script:JavaExe -eq $script:BundledJava) {
            Write-Row 'JAVA' 'bundled runtime  (Temurin 8)' 'Green'
        } else {
            Write-Row 'JAVA' (Shorten-Path (Split-Path -Parent (Split-Path -Parent $script:JavaExe)) 46) 'Green'
        }
    } else {
        Write-Row 'JAVA' 'not found  -  press 5 to get Java 8' 'Red'
    }

    if ($script:JarExists) {
        $rel = $script:JarPath
        if ($rel.StartsWith($script:AppRoot, [StringComparison]::OrdinalIgnoreCase)) {
            $rel = $rel.Substring($script:AppRoot.Length).TrimStart('\')
        }
        Write-Row 'CLIENT' ($rel + '   ' + $script:JarMb + ' MB') 'Green'
    } else {
        Write-Row 'CLIENT' 'jar not found' 'Red'
    }

    Write-Row 'DATA' (Shorten-Path $script:DataDir 46) 'Cyan'

    if ($script:LogTime) {
        Write-Row 'LOG' ('latest.log   ' + $script:LogTime) 'DarkGray'
    } else {
        Write-Row 'LOG' 'no logs yet' 'DarkGray'
    }

    if ($script:Running) {
        Write-Row 'SESSION' ('client running  (PID ' + $script:GameProcess.Id + ')') 'Cyan'
    } else {
        Write-Row 'SESSION' 'idle' 'DarkGray'
    }

    Write-Host ''
    Write-Host '   ----------------------------------------------------------------' -ForegroundColor DarkGray
    Write-Host ''

    foreach ($item in (Get-Menu)) {
        Write-Host ('     [' + $item.Key + ']  ') -ForegroundColor Magenta -NoNewline
        Write-Host $item.Label.PadRight(20) -ForegroundColor White -NoNewline
        Write-Host $item.Hint -ForegroundColor DarkGray
    }

    Write-Host ''
    if ($script:Notice) {
        Write-Host ('   ' + $script:Notice.Text) -ForegroundColor $script:Notice.Color
        Write-Host ''
    }
    Write-Host '   press a number   //   R refresh' -ForegroundColor DarkGray
    Write-Host '   the game keeps running after you exit the launcher' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '   select > ' -ForegroundColor Magenta -NoNewline
}

# ============================================================
#  Input
# ============================================================
function Wait-AnyKey {
    if ([Console]::IsInputRedirected) { return }
    try { [void]$Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown') } catch { }
}

function Read-Choice {
    if ([Console]::IsInputRedirected) {
        $line = [Console]::In.ReadLine()
        if ($null -eq $line) { return '' }
        return $line.Trim()
    }
    try {
        $ki = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
        $ch = [string]$ki.Character
        if ([string]::IsNullOrEmpty($ch)) { return '' }
        return $ch.Trim()
    } catch {
        return ([string](Read-Host)).Trim()
    }
}

# ============================================================
#  Actions
# ============================================================
function Invoke-Launch {
    if (-not $script:JavaExe) {
        Set-Notice 'Java 8 not found. Press 5 to open the download page.' 'Red'
        return
    }
    if (-not $script:JarExists) {
        Set-Notice ('Client jar not found: ' + $script:JarPath) 'Red'
        return
    }
    if ($script:Running) {
        Set-Notice ('Client is already running (PID ' + $script:GameProcess.Id + ').') 'Yellow'
        return
    }
    try {
        if (-not [IO.Directory]::Exists($script:DataDir)) {
            [void][IO.Directory]::CreateDirectory($script:DataDir)
        }
        $logDir = Join-Path $script:DataDir 'logs'
        if (-not [IO.Directory]::Exists($logDir)) {
            [void][IO.Directory]::CreateDirectory($logDir)
        }
        $outLog = Join-Path $logDir 'launcher-output.log'
        $errLog = Join-Path $logDir 'launcher-error.log'

        # Detached java process: no console window, output goes to log files
        # so the launcher menu stays clean.
        $javaArgs = @('-Xmx2G', '-XX:+UseG1GC', '-jar', ('"' + $script:JarPath + '"'))
        $script:GameProcess = Start-Process -FilePath $script:JavaExe `
            -ArgumentList $javaArgs `
            -WorkingDirectory $script:DataDir `
            -RedirectStandardOutput $outLog `
            -RedirectStandardError $errLog `
            -WindowStyle Hidden `
            -PassThru
        Set-Notice ('Client started, PID ' + $script:GameProcess.Id + '.') 'Green'
    } catch {
        Set-Notice ('Launch failed: ' + $_.Exception.Message) 'Red'
    }
}

function Invoke-Rebuild {
    if (-not [IO.File]::Exists($script:Gradle)) {
        Set-Notice 'gradlew.bat was not found in the project folder.' 'Red'
        return
    }
    if (-not [IO.File]::Exists($script:BuildBat)) {
        Set-Notice 'build-client.bat was not found in the project folder.' 'Red'
        return
    }
    try {
        Start-Process -FilePath $script:BuildBat -WorkingDirectory $script:AppRoot | Out-Null
        Set-Notice 'Rebuilding client. A build console window will open.' 'Yellow'
    } catch {
        Set-Notice ('Could not start the build: ' + $_.Exception.Message) 'Red'
    }
}

function Invoke-RunClient {
    if (-not [IO.File]::Exists($script:Gradle)) {
        Set-Notice 'gradlew.bat was not found in the project folder.' 'Red'
        return
    }
    try {
        Start-Process -FilePath $env:ComSpec -ArgumentList '/c gradlew.bat runClient' -WorkingDirectory $script:AppRoot | Out-Null
        Set-Notice 'Gradle runClient started. A console window will open.' 'Yellow'
    } catch {
        Set-Notice ('Could not start Gradle: ' + $_.Exception.Message) 'Red'
    }
}

function Open-Folder([string]$path) {
    if (-not [IO.Directory]::Exists($path)) {
        [void][IO.Directory]::CreateDirectory($path)
    }
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $path + '"')
}

function Invoke-OpenData {
    try {
        Open-Folder $script:DataDir
        Set-Notice 'Opened the client data folder.' 'Green'
    } catch {
        Set-Notice ('Could not open the data folder: ' + $_.Exception.Message) 'Red'
    }
}

function Invoke-OpenJars {
    try {
        Open-Folder (Split-Path -Parent $script:JarPath)
        Set-Notice 'Opened the jar folder.' 'Green'
    } catch {
        Set-Notice ('Could not open the jar folder: ' + $_.Exception.Message) 'Red'
    }
}

function Invoke-OpenJava {
    try {
        Start-Process 'https://adoptium.net/temurin/releases/?version=8&os=windows&arch=x64&package=jre'
        Set-Notice 'Opened the Temurin 8 download page in your browser.' 'Green'
    } catch {
        Set-Notice ('Could not open the browser: ' + $_.Exception.Message) 'Red'
    }
}

function Invoke-OpenMinecraft {
    try {
        Open-Folder (Join-Path $env:APPDATA '.minecraft')
        Set-Notice 'Opened the Minecraft folder.' 'Green'
    } catch {
        Set-Notice ('Could not open the Minecraft folder: ' + $_.Exception.Message) 'Red'
    }
}

# Returns $true when the launcher should close.
function Invoke-Action([string]$id) {
    switch ($id) {
        'launch'    { Invoke-Launch }
        'rebuild'   { Invoke-Rebuild }
        'runclient' { Invoke-RunClient }
        'java'      { Invoke-OpenJava }
        'mc'        { Invoke-OpenMinecraft }
        'data'      { Invoke-OpenData }
        'jars'      { Invoke-OpenJars }
        'exit'      { return $true }
    }
    return $false
}

# ============================================================
#  Startup
# ============================================================
# The old GUI launcher wrote PNG/ICO caches next to itself. Remove leftovers
# so nothing shows up on the desktop, then never write launcher art again.
function Remove-StaleArt {
    $names = @(
        'launcher-bg-v1.png', 'launcher-ui-v1.png',
        'launcher-bg-v2.png', 'launcher-ui-v2.png',
        'launcher-icon.png', 'launcher-icon.ico',
        'launcher-preview.png', 'launcher-smoke.png'
    )
    foreach ($n in $names) {
        $p = Join-Path $script:AppRoot $n
        if ([IO.File]::Exists($p)) {
            try { Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue } catch { }
        }
    }
}

try { $Host.UI.RawUI.WindowTitle = 'Augustus Pasta' } catch { }

Remove-StaleArt
$script:JavaExe = Find-Java8
Update-State

if ($SmokeTest) {
    Draw-Screen
    Write-Host ''
    Write-Host ('   smoke: portable=' + $script:Portable + '  java=' + [string]$script:JavaExe) -ForegroundColor DarkGray
    exit 0
}

while ($true) {
    Update-State
    Draw-Screen
    $choice = Read-Choice

    if ([string]::IsNullOrEmpty($choice)) {
        if ([Console]::IsInputRedirected) { break }
        continue
    }

    if ($choice -eq 'r' -or $choice -eq 'R') {
        $script:Notice = $null
        $script:JavaExe = Find-Java8
        continue
    }

    $item = (Get-Menu) | Where-Object { $_.Key -eq $choice } | Select-Object -First 1
    if ($null -eq $item) {
        $script:Notice = @{ Text = ('No such option: ' + $choice); Color = 'Yellow' }
        continue
    }

    $script:Notice = $null
    $quit = Invoke-Action $item.Id
    if ($quit) { break }

    Update-State
    Draw-Screen
    Wait-AnyKey
}

try { Clear-Host } catch { }
Write-Host ''
Write-Host '   Augustus Pasta closed. Have fun.' -ForegroundColor Magenta
Write-Host ''
