param(
    [switch]$Preview,
    [switch]$SmokeTest,
    [string]$PreviewPath = ''
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

try { [System.Windows.Forms.Application]::EnableVisualStyles() } catch { }

$script:AppRoot = $PSScriptRoot
if ([string]::IsNullOrEmpty($script:AppRoot)) {
    $script:AppRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
}

$script:DataDir  = Join-Path $script:AppRoot 'Augustus By Fun pan4ur'
$script:Gradle   = Join-Path $script:AppRoot 'gradlew.bat'
$script:BuildBat = Join-Path $script:AppRoot 'build-client.bat'
$script:IconPng  = Join-Path $script:AppRoot 'launcher-icon.png'
$script:IconIco  = Join-Path $script:AppRoot 'launcher-icon.ico'

# Java runtime shipped inside the release package (portable builds).
$script:BundledJava = Join-Path $script:AppRoot 'runtime\bin\java.exe'

# Release layout: client\OpenAugustus-Plus.jar next to the launcher.
# Developer layout: build\libs\OpenAugustus-Plus.jar produced by Gradle.
$script:JarCandidates = @(
    (Join-Path $script:AppRoot 'client\OpenAugustus-Plus.jar'),
    (Join-Path $script:AppRoot 'OpenAugustus-Plus.jar'),
    (Join-Path $script:AppRoot 'build\libs\OpenAugustus-Plus.jar')
)

# Without gradlew.bat this is a released launcher, not a source checkout.
$script:Portable = -not [IO.File]::Exists($script:Gradle)

$script:JarPath = $script:JarCandidates[2]
if ($script:Portable) { $script:JarPath = $script:JarCandidates[0] }
foreach ($cand in $script:JarCandidates) {
    if ([IO.File]::Exists($cand)) { $script:JarPath = $cand; break }
}

$script:W = 1100
$script:H = 720
$script:ArtVersion = 'v1'
$script:ForceArt = $false

$script:C = @{
    Pink    = [Drawing.Color]::FromArgb(255, 255, 64, 178)
    PinkHot = [Drawing.Color]::FromArgb(255, 255, 128, 216)
    Magenta = [Drawing.Color]::FromArgb(255, 198, 74, 255)
    Purple  = [Drawing.Color]::FromArgb(255, 140, 92, 255)
    Blue    = [Drawing.Color]::FromArgb(255, 72, 140, 255)
    Cyan    = [Drawing.Color]::FromArgb(255, 64, 226, 255)
    Orange  = [Drawing.Color]::FromArgb(255, 255, 171, 64)
    Green   = [Drawing.Color]::FromArgb(255, 74, 238, 158)
    Red     = [Drawing.Color]::FromArgb(255, 255, 86, 110)
    Amber   = [Drawing.Color]::FromArgb(255, 255, 196, 92)
    Text    = [Drawing.Color]::FromArgb(255, 244, 238, 255)
    Muted   = [Drawing.Color]::FromArgb(255, 162, 148, 192)
    Dim     = [Drawing.Color]::FromArgb(255, 112, 100, 142)
    White   = [Drawing.Color]::FromArgb(255, 255, 255, 255)
    Black   = [Drawing.Color]::FromArgb(255, 0, 0, 0)
}

function New-CA([Drawing.Color]$c, [int]$a) {
    if ($a -lt 0) { $a = 0 }
    if ($a -gt 255) { $a = 255 }
    return [Drawing.Color]::FromArgb($a, $c.R, $c.G, $c.B)
}

function Set-GQ([Drawing.Graphics]$g) {
    $g.SmoothingMode      = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode  = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode    = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [Drawing.Drawing2D.CompositingQuality]::HighQuality
    $g.TextRenderingHint  = [Drawing.Text.TextRenderingHint]::AntiAliasGridFit
}

function New-RoundPath([single]$x, [single]$y, [single]$w, [single]$h, [single]$r) {
    $p = [Drawing.Drawing2D.GraphicsPath]::new()
    if ($r -le 0) {
        $p.AddRectangle([Drawing.RectangleF]::new($x, $y, $w, $h))
        return $p
    }
    $d = $r * 2
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}

function New-TextPath([string]$text, [Drawing.FontFamily]$family, [single]$size, [Drawing.FontStyle]$style, [single]$x, [single]$y) {
    $fmt = [Drawing.StringFormat]::new()
    $fmt.Alignment = [Drawing.StringAlignment]::Near
    $fmt.LineAlignment = [Drawing.StringAlignment]::Near
    $path = [Drawing.Drawing2D.GraphicsPath]::new()
    $path.AddString($text, $family, [int]$style, $size, [Drawing.PointF]::new($x, $y), $fmt)
    $fmt.Dispose()
    return $path
}

function New-Solid([Drawing.Color]$c, [int]$a) {
    return [Drawing.SolidBrush]::new((New-CA $c $a))
}

function New-Pen([Drawing.Color]$c, [int]$a, [single]$w) {
    $p = [Drawing.Pen]::new((New-CA $c $a), $w)
    $p.StartCap = [Drawing.Drawing2D.LineCap]::Round
    $p.EndCap = [Drawing.Drawing2D.LineCap]::Round
    return $p
}

function Measure-Text([Drawing.Graphics]$g, [string]$text, [Drawing.Font]$font) {
    $sf = [Drawing.StringFormat]::GenericTypographic
    return $g.MeasureString($text, $font, [Drawing.PointF]::new(0, 0), $sf)
}

function Draw-TextRight([Drawing.Graphics]$g, [string]$text, [Drawing.Font]$font, [Drawing.Brush]$brush, [single]$right, [single]$y) {
    $m = Measure-Text $g $text $font
    $sf = [Drawing.StringFormat]::GenericTypographic
    $g.DrawString($text, $font, $brush, [single]($right - $m.Width), [single]$y, $sf)
}

function Draw-TextCenter([Drawing.Graphics]$g, [string]$text, [Drawing.Font]$font, [Drawing.Brush]$brush, [Drawing.RectangleF]$rect) {
    $sf = [Drawing.StringFormat]::new()
    $sf.Alignment = [Drawing.StringAlignment]::Center
    $sf.LineAlignment = [Drawing.StringAlignment]::Center
    $g.DrawString($text, $font, $brush, $rect, $sf)
    $sf.Dispose()
}

function Draw-Tracked([Drawing.Graphics]$g, [string]$text, [Drawing.Font]$font, [Drawing.Brush]$brush, [single]$x, [single]$y, [single]$track) {
    $sf = [Drawing.StringFormat]::GenericTypographic
    $cx = $x
    foreach ($ch in $text.ToCharArray()) {
        $s = [string]$ch
        if ($s -eq ' ') {
            $cx += 4.0 + $track
            continue
        }
        $g.DrawString($s, $font, $brush, [single]$cx, [single]$y, $sf)
        $m = $g.MeasureString($s, $font, [Drawing.PointF]::new(0, 0), $sf)
        $cx += $m.Width + $track
    }
}

function Add-RadialGlow([Drawing.Graphics]$g, [single]$cx, [single]$cy, [single]$rx, [Drawing.Color]$c, [int]$alpha) {
    $ry = $rx * 0.82
    $path = [Drawing.Drawing2D.GraphicsPath]::new()
    $path.AddEllipse($cx - $rx, $cy - $ry, $rx * 2, $ry * 2)
    $br = [Drawing.Drawing2D.PathGradientBrush]::new($path)
    $br.CenterPoint = [Drawing.PointF]::new($cx, $cy)
    $br.CenterColor = (New-CA $c $alpha)
    $edge = (New-CA $c 0)
    $n = $path.PointCount
    $colors = New-Object 'System.Drawing.Color[]' $n
    for ($i = 0; $i -lt $n; $i++) { $colors[$i] = $edge }
    $br.SurroundColors = $colors
    $br.FocusScales = [Drawing.PointF]::new(0.12, 0.12)
    $g.FillPath($br, $path)
    $br.Dispose()
    $path.Dispose()
}

function New-BgBitmap {
    $bmp = [Drawing.Bitmap]::new($script:W, $script:H, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    Set-GQ $g

    $rect = [Drawing.Rectangle]::new(0, 0, $script:W, $script:H)

    $base = [Drawing.Drawing2D.LinearGradientBrush]::new(
        [Drawing.Point]::new(0, 0),
        [Drawing.Point]::new($script:W, $script:H),
        [Drawing.Color]::FromArgb(255, 30, 6, 54),
        [Drawing.Color]::FromArgb(255, 3, 1, 9))
    $blend = [Drawing.Drawing2D.ColorBlend]::new(4)
    $blend.Positions = [single[]]@(0.0, 0.38, 0.72, 1.0)
    $blend.Colors = [Drawing.Color[]]@(
        [Drawing.Color]::FromArgb(255, 32, 7, 58),
        [Drawing.Color]::FromArgb(255, 15, 3, 32),
        [Drawing.Color]::FromArgb(255, 9, 2, 22),
        [Drawing.Color]::FromArgb(255, 2, 0, 7))
    $base.InterpolationColors = $blend
    $g.FillRectangle($base, $rect)
    $base.Dispose()

    Add-RadialGlow $g 260 150 620 $script:C.Magenta 118
    Add-RadialGlow $g 150 620 520 $script:C.Cyan 66
    Add-RadialGlow $g 520 300 460 $script:C.Purple 58
    Add-RadialGlow $g 940 520 560 $script:C.Pink 92
    Add-RadialGlow $g 760 40 380 $script:C.Blue 58

    $rnd = [Random]::new(20261201)
    for ($i = 0; $i -lt 5; $i++) {
        $nx = $rnd.Next(0, $script:W)
        $ny = $rnd.Next(0, [int]($script:H * 0.8))
        $nr = $rnd.Next(90, 260)
        $pick = @($script:C.Pink, $script:C.Purple, $script:C.Cyan, $script:C.Blue)[$rnd.Next(0, 4)]
        Add-RadialGlow $g $nx $ny $nr $pick ($rnd.Next(14, 34))
    }

    # retro sun on the horizon
    $sx = 950.0
    $sy = 560.0
    $sr = 150.0
    $sunPath = [Drawing.Drawing2D.GraphicsPath]::new()
    $sunPath.AddEllipse($sx - $sr, $sy - $sr, $sr * 2, $sr * 2)
    $g.SetClip($sunPath)
    $sunRect = [Drawing.Rectangle]::new([int]($sx - $sr), [int]($sy - $sr), [int]($sr * 2), [int]($sr * 2))
    $sunBr = [Drawing.Drawing2D.LinearGradientBrush]::new(
        $sunRect,
        [Drawing.Color]::FromArgb(112, 255, 64, 178),
        [Drawing.Color]::FromArgb(86, 255, 171, 64),
        [Drawing.Drawing2D.LinearGradientMode]::Vertical)
    $g.FillRectangle($sunBr, $sunRect)
    $sunBr.Dispose()
    $slit = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(190, 4, 1, 10))
    for ($i = 0; $i -lt 11; $i++) {
        $t = $i / 10.0
        $yy = $sy + 6 + ($sr - 6) * $t
        $hh = 1.5 + 10 * $t
        $g.FillRectangle($slit, [single]($sx - $sr), [single]$yy, [single]($sr * 2), [single]$hh)
    }
    $slit.Dispose()
    $g.ResetClip()
    $rim = New-Pen $script:C.PinkHot 105 1.4
    $g.DrawEllipse($rim, [single]($sx - $sr), [single]($sy - $sr), [single]($sr * 2), [single]($sr * 2))
    $rim.Dispose()
    $sunPath.Dispose()

    # perspective grid
    $horizon = 560.0
    $gridPen = [Drawing.Pen]::new([Drawing.Color]::FromArgb(30, 96, 224, 255), 1.0)
    for ($i = 0; $i -lt 14; $i++) {
        $t = [Math]::Pow($i / 13.0, 2.0)
        $yy = $horizon + (($script:H - $horizon) * $t)
        $a = [int](12 + 40 * $t)
        $gridPen.Color = [Drawing.Color]::FromArgb($a, 96, 224, 255)
        $g.DrawLine($gridPen, [single]0, [single]$yy, [single]$script:W, [single]$yy)
    }
    for ($i = -10; $i -le 22; $i++) {
        $xb = ($script:W * $i) / 12.0
        $gridPen.Color = [Drawing.Color]::FromArgb(18, 120, 180, 255)
        $g.DrawLine($gridPen, [single]$sx, [single]$horizon, [single]$xb, [single]($script:H + 20))
    }
    $gridPen.Dispose()

    # planet rings behind the title
    $g.TranslateTransform(240, 168)
    $g.RotateTransform(-16)
    $ring1 = New-Pen $script:C.Pink 44 1.2
    $g.DrawEllipse($ring1, -250, -74, 500, 148)
    $ring1.Dispose()
    $ring2 = New-Pen $script:C.Cyan 26 1.0
    $g.DrawEllipse($ring2, -288, -92, 576, 184)
    $ring2.Dispose()
    $g.ResetTransform()

    # stars
    $core = [Drawing.SolidBrush]::new([Drawing.Color]::White)
    $halo = [Drawing.SolidBrush]::new([Drawing.Color]::White)
    for ($i = 0; $i -lt 165; $i++) {
        $x = $rnd.NextDouble() * $script:W
        $y = $rnd.NextDouble() * ($script:H * 0.85)
        $r = 0.6 + $rnd.NextDouble() * 1.5
        $a = $rnd.Next(30, 190)
        $tint = $rnd.Next(0, 3)
        if ($tint -eq 0) { $c = $script:C.White }
        elseif ($tint -eq 1) { $c = $script:C.PinkHot }
        else { $c = $script:C.Cyan }
        $halo.Color = (New-CA $c ([int]($a * 0.22)))
        $g.FillEllipse($halo, [single]($x - $r * 2.4), [single]($y - $r * 2.4), [single]($r * 4.8), [single]($r * 4.8))
        $core.Color = (New-CA $c $a)
        $g.FillEllipse($core, [single]($x - $r), [single]($y - $r), [single]($r * 2), [single]($r * 2))
    }
    $core.Dispose()
    $halo.Dispose()

    # sparkles
    $spark = [Drawing.Pen]::new([Drawing.Color]::FromArgb(120, 255, 220, 250), 1.0)
    for ($i = 0; $i -lt 7; $i++) {
        $x = $rnd.NextDouble() * $script:W
        $y = $rnd.NextDouble() * 360
        $s = 3 + $rnd.NextDouble() * 5
        $g.DrawLine($spark, [single]($x - $s), [single]$y, [single]($x + $s), [single]$y)
        $g.DrawLine($spark, [single]$x, [single]($y - $s), [single]$x, [single]($y + $s))
    }
    $spark.Dispose()

    # grain
    $noise = [Drawing.SolidBrush]::new([Drawing.Color]::Black)
    for ($i = 0; $i -lt 850; $i++) {
        $x = $rnd.Next(0, $script:W)
        $y = $rnd.Next(0, $script:H)
        if ($rnd.Next(0, 3) -eq 0) {
            $noise.Color = [Drawing.Color]::FromArgb($rnd.Next(8, 26), 255, 255, 255)
        } else {
            $noise.Color = [Drawing.Color]::FromArgb($rnd.Next(10, 30), 0, 0, 0)
        }
        $g.FillRectangle($noise, $x, $y, 1, 1)
    }
    $noise.Dispose()

    # vignette
    $vigPath = [Drawing.Drawing2D.GraphicsPath]::new()
    $vigPath.AddRectangle($rect)
    $vig = [Drawing.Drawing2D.PathGradientBrush]::new($vigPath)
    $vig.CenterColor = [Drawing.Color]::FromArgb(0, 0, 0, 0)
    $vig.SurroundColors = [Drawing.Color[]]@(
        [Drawing.Color]::FromArgb(165, 0, 0, 0),
        [Drawing.Color]::FromArgb(165, 0, 0, 0),
        [Drawing.Color]::FromArgb(165, 0, 0, 0),
        [Drawing.Color]::FromArgb(165, 0, 0, 0))
    $vig.FocusScales = [Drawing.PointF]::new(0.45, 0.45)
    $g.FillRectangle($vig, $rect)
    $vig.Dispose()
    $vigPath.Dispose()

    $g.Dispose()
    return $bmp
}

# ============================================================
#  State
# ============================================================
$script:UI = @{}
$script:Brushes = @{}
$script:Buttons = @()
$script:HoverId = ''
$script:PressedId = ''
$script:Mouse = [Drawing.Point]::new(-1, -1)
$script:Busy = ''
$script:GameProcess = $null
$script:TaskProcess = $null
$script:TaskKind = ''
$script:AfterBuildLaunch = $false
$script:JavaExe = $null
$script:JarExists = $false
$script:JarSizeMb = 0
$script:JarDate = ''
$script:LogCount = 0
$script:LogLatest = ''
$script:StatusText = 'Initializing launcher...'
$script:StatusKind = 'idle'
$script:LastLaunch = ''
$script:ValuesDirty = $true
$script:NowMs = 0
$script:Particles = @()
$script:Dragging = $false
$script:DragOffset = [Drawing.Point]::new(0, 0)
$script:StartedAt = [DateTime]::Now
$script:SmokeDeadline = 0
$script:ExitCode = 0

# ============================================================
#  Java 8 detection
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
#  Status and assets
# ============================================================
function Update-Assets {
    $script:JarExists = [IO.File]::Exists($script:JarPath)
    if ($script:JarExists) {
        $fi = [IO.FileInfo]::new($script:JarPath)
        $script:JarSizeMb = [int][Math]::Round($fi.Length / 1MB)
        $script:JarDate = $fi.LastWriteTime.ToString('dd.MM.yyyy  HH:mm')
    } else {
        $script:JarSizeMb = 0
        $script:JarDate = ''
    }
    $script:LogCount = 0
    $script:LogLatest = ''
    $logs = Join-Path $script:DataDir 'logs'
    if ([IO.Directory]::Exists($logs)) {
        $files = [IO.Directory]::GetFiles($logs)
        $script:LogCount = $files.Length
        $latest = Join-Path $logs 'latest.log'
        if ([IO.File]::Exists($latest)) {
            $li = [IO.FileInfo]::new($latest)
            $script:LogLatest = $li.LastWriteTime.ToString('HH:mm')
        }
    }
    $script:ValuesDirty = $true
}

function Set-Status([string]$text, [string]$kind) {
    $script:StatusText = $text
    $script:StatusKind = $kind
    $script:ValuesDirty = $true
}

function Limit-Text([string]$s, [int]$n) {
    if ($null -eq $s) { return '' }
    if ($s.Length -le $n) { return $s }
    return $s.Substring(0, $n - 3) + '...'
}

function Shorten-JavaHome([string]$exe) {
    try {
        $home = Split-Path -Parent (Split-Path -Parent $exe)
        if ($home.Length -gt 42) { return '...' + $home.Substring($home.Length - 39) }
        return $home
    } catch {
        return $exe
    }
}

function Get-PillState {
    if ($script:Busy) {
        return @{ Text = 'WORKING'; Color = $script:C.Amber }
    }
    if ($script:GameProcess -and -not $script:GameProcess.HasExited) {
        return @{ Text = 'CLIENT RUNNING'; Color = $script:C.Cyan }
    }
    if (-not $script:JavaExe -or -not $script:JarExists) {
        return @{ Text = 'SETUP REQUIRED'; Color = $script:C.Red }
    }
    return @{ Text = 'ALL SYSTEMS GO'; Color = $script:C.Green }
}

# ============================================================
#  Particles
# ============================================================
function Initialize-Particles {
    $rnd = [Random]::new(424242)
    $list = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt 46; $i++) {
        [void]$list.Add(@{
            X = $rnd.NextDouble() * $script:W
            Y = $rnd.NextDouble() * $script:H
            R = 0.7 + $rnd.NextDouble() * 1.8
            Spd = 4 + $rnd.NextDouble() * 14
            Phase = $rnd.NextDouble() * 6.28
            Ci = $rnd.Next(0, 4)
            A = $rnd.Next(35, 140)
        })
    }
    $script:Particles = $list
}

# ============================================================
#  UI resources
# ============================================================
function Get-FontFamily([string]$preferred, [string]$fallback) {
    try { return [Drawing.FontFamily]::new($preferred) }
    catch { return [Drawing.FontFamily]::new($fallback) }
}

function New-PxF([Drawing.FontFamily]$family, [single]$size, [Drawing.FontStyle]$style) {
    return [Drawing.Font]::new($family, $size, $style, [Drawing.GraphicsUnit]::Pixel)
}

function Initialize-Ui {
    $famTech = Get-FontFamily 'Bahnschrift' 'Segoe UI'
    $famText = Get-FontFamily 'Segoe UI' 'Tahoma'
    $famMono = Get-FontFamily 'Consolas' 'Courier New'

    $script:UI.FamTitle = $famTech
    $script:UI.FontLogo      = New-PxF $famTech 17 ([Drawing.FontStyle]::Bold)
    $script:UI.FontTopTitle  = New-PxF $famTech 13 ([Drawing.FontStyle]::Bold)
    $script:UI.FontTopSub    = New-PxF $famText 7.0 ([Drawing.FontStyle]::Regular)
    $script:UI.FontOverline  = New-PxF $famText 8.2 ([Drawing.FontStyle]::Bold)
    $script:UI.FontSubtitle  = New-PxF $famText 9.4 ([Drawing.FontStyle]::Regular)
    $script:UI.FontBtnLabel  = New-PxF $famTech 12.5 ([Drawing.FontStyle]::Bold)
    $script:UI.FontBtnSub    = New-PxF $famText 8.2 ([Drawing.FontStyle]::Regular)
    $script:UI.FontCardHead  = New-PxF $famText 8.4 ([Drawing.FontStyle]::Bold)
    $script:UI.FontRowLabel  = New-PxF $famText 7.0 ([Drawing.FontStyle]::Bold)
    $script:UI.FontRowValue  = New-PxF $famTech 11.5 ([Drawing.FontStyle]::Bold)
    $script:UI.FontRowSub    = New-PxF $famText 7.0 ([Drawing.FontStyle]::Regular)
    $script:UI.FontPill      = New-PxF $famText 7.8 ([Drawing.FontStyle]::Bold)
    $script:UI.FontStatus    = New-PxF $famText 8.4 ([Drawing.FontStyle]::Regular)
    $script:UI.FontTiny      = New-PxF $famText 6.9 ([Drawing.FontStyle]::Regular)
    $script:UI.FontMono      = New-PxF $famMono 8.4 ([Drawing.FontStyle]::Regular)
    $script:UI.FontVersion   = New-PxF $famMono 7.4 ([Drawing.FontStyle]::Regular)

    $script:Brushes.Text    = New-Solid $script:C.Text 255
    $script:Brushes.Muted   = New-Solid $script:C.Muted 255
    $script:Brushes.Dim     = New-Solid $script:C.Dim 255
    $script:Brushes.White   = New-Solid $script:C.White 255
    $script:Brushes.Pink    = New-Solid $script:C.Pink 255
    $script:Brushes.PinkHot = New-Solid $script:C.PinkHot 255
    $script:Brushes.Cyan    = New-Solid $script:C.Cyan 255
    $script:Brushes.Green   = New-Solid $script:C.Green 255
    $script:Brushes.Red     = New-Solid $script:C.Red 255
    $script:Brushes.Amber   = New-Solid $script:C.Amber 255
    $script:Brushes.Purple  = New-Solid $script:C.Purple 255

    $script:UI.ParticleColors = @($script:C.PinkHot, $script:C.Cyan, $script:C.White, $script:C.Purple)
    $script:UI.ParticleCore = @()
    $script:UI.ParticleHalo = @()
    foreach ($pc in $script:UI.ParticleColors) {
        $script:UI.ParticleCore += (New-Solid $pc 180)
        $script:UI.ParticleHalo += (New-Solid $pc 40)
    }

    if ($script:Portable) {
        $script:Buttons = @(
            @{ Id = 'launch'; Label = 'LAUNCH CLIENT';    Sub = 'Start Augustus Pasta on Java 8';             Accent = $script:C.Pink;   Icon = 'play';     X = 44; Y = 266 },
            @{ Id = 'java';   Label = 'GET JAVA 8';       Sub = 'Temurin 8 download (only if launch fails)';  Accent = $script:C.Purple; Icon = 'download'; X = 44; Y = 325 },
            @{ Id = 'mc';     Label = 'OPEN GAME FOLDER'; Sub = 'Minecraft worlds, options and resourcepacks'; Accent = $script:C.Blue;   Icon = 'cube';     X = 44; Y = 384 },
            @{ Id = 'data';   Label = 'OPEN CLIENT DATA'; Sub = 'Configs, settings, logs and cosmetics';       Accent = $script:C.Cyan;   Icon = 'folder';   X = 44; Y = 443 },
            @{ Id = 'jars';   Label = 'OPEN JAR FOLDER';  Sub = 'Client jar and libraries';                    Accent = $script:C.Orange; Icon = 'archive';  X = 44; Y = 502 },
            @{ Id = 'exit';   Label = 'EXIT LAUNCHER';    Sub = 'Close this window, keep the game running';    Accent = $script:C.Red;    Icon = 'power';    X = 44; Y = 561 }
        )
    } else {
        $script:Buttons = @(
            @{ Id = 'launch';    Label = 'LAUNCH CLIENT';     Sub = 'Start Augustus Pasta with Java 8';          Accent = $script:C.Pink;   Icon = 'play';     X = 44; Y = 266 },
            @{ Id = 'rebuild';   Label = 'REBUILD AND LAUNCH'; Sub = 'Compile the jar, then start the client';   Accent = $script:C.Purple; Icon = 'rebuild';  X = 44; Y = 325 },
            @{ Id = 'runclient'; Label = 'GRADLE RUNCLIENT';  Sub = 'Developer launch through Gradle';            Accent = $script:C.Blue;   Icon = 'terminal'; X = 44; Y = 384 },
            @{ Id = 'data';      Label = 'OPEN CLIENT DATA';  Sub = 'Configs, settings, logs and cosmetics';      Accent = $script:C.Cyan;   Icon = 'folder';   X = 44; Y = 443 },
            @{ Id = 'jars';      Label = 'OPEN JAR FOLDER';   Sub = 'Compiled client and libraries';              Accent = $script:C.Orange; Icon = 'archive';  X = 44; Y = 502 },
            @{ Id = 'exit';      Label = 'EXIT LAUNCHER';     Sub = 'Close this window, keep the game running';   Accent = $script:C.Red;    Icon = 'power';    X = 44; Y = 561 }
        )
    }
    foreach ($b in $script:Buttons) {
        $b.Rect = [Drawing.Rectangle]::new([int]$b.X, [int]$b.Y, 660, 50)
        $b.Hover = 0.0
        $b.Path = New-RoundPath ([single]$b.X) ([single]$b.Y) 660 50 12
        $b.GlowPens = @(
            (New-Pen $b.Accent 10 10),
            (New-Pen $b.Accent 16 6),
            (New-Pen $b.Accent 26 3)
        )
        $b.BorderPen = New-Pen $b.Accent 70 1.0
        $b.BorderHot = New-Pen $b.Accent 200 1.2
        $b.FillBrush = New-Solid $script:C.Black 92
        $b.HoverBrush = New-Solid $b.Accent 24
        $b.IconBrush = New-Solid $b.Accent 20
        $b.IconPen = New-Pen $b.Accent 200 1.6
        $b.IconGlow = New-Pen $b.Accent 45 4.5
        $b.ChevronPen = New-Pen $b.Accent 120 1.6
        $b.ChevronHot = New-Pen $b.Accent 240 1.8
    }

    $bgCache = Join-Path $script:AppRoot ('launcher-bg-' + $script:ArtVersion + '.png')
    $uiCache = Join-Path $script:AppRoot ('launcher-ui-' + $script:ArtVersion + '.png')
    $script:UI.Bg = $null
    $script:UI.Static = $null
    $script:UI.Values = $null

    if (-not $script:ForceArt) {
        try {
            if ([IO.File]::Exists($bgCache) -and [IO.File]::Exists($uiCache)) {
                $script:UI.Bg = [Drawing.Image]::FromFile($bgCache)
                $script:UI.Static = [Drawing.Image]::FromFile($uiCache)
            }
        } catch {
            $script:UI.Bg = $null
            $script:UI.Static = $null
        }
    }

    if (-not $script:UI.Bg) {
        $script:UI.Bg = New-BgBitmap
        try { $script:UI.Bg.Save($bgCache, [Drawing.Imaging.ImageFormat]::Png) } catch { }
    }
    if (-not $script:UI.Static) {
        $script:UI.Static = Build-StaticLayer
        try { $script:UI.Static.Save($uiCache, [Drawing.Imaging.ImageFormat]::Png) } catch { }
    }
}

# ============================================================
#  Static UI drawing
# ============================================================
function Draw-Icon([Drawing.Graphics]$g, [string]$kind, [single]$cx, [single]$cy, [Drawing.Pen]$pen, [Drawing.Color]$color) {
    $fill = [Drawing.SolidBrush]::new($color)
    switch ($kind) {
        'play' {
            $pts = [Drawing.PointF[]]@(
                [Drawing.PointF]::new($cx - 3.5, $cy - 6.0),
                [Drawing.PointF]::new($cx - 3.5, $cy + 6.0),
                [Drawing.PointF]::new($cx + 6.5, $cy))
            $g.FillPolygon($fill, $pts)
        }
        'rebuild' {
            $g.DrawArc($pen, $cx - 6.5, $cy - 6.5, 13.0, 13.0, 40.0, 280.0)
            $pts = [Drawing.PointF[]]@(
                [Drawing.PointF]::new($cx + 2.6, $cy - 8.8),
                [Drawing.PointF]::new($cx + 8.6, $cy - 5.4),
                [Drawing.PointF]::new($cx + 4.8, $cy - 1.6))
            $g.FillPolygon($fill, $pts)
        }
        'terminal' {
            $g.DrawLine($pen, $cx - 6.5, $cy - 4.0, $cx - 1.5, $cy)
            $g.DrawLine($pen, $cx - 1.5, $cy, $cx - 6.5, $cy + 4.0)
            $g.DrawLine($pen, $cx + 0.5, $cy + 5.0, $cx + 6.5, $cy + 5.0)
        }
        'folder' {
            $p = [Drawing.Drawing2D.GraphicsPath]::new()
            $p.AddLine($cx - 7.0, $cy + 5.0, $cx - 7.0, $cy - 5.0)
            $p.AddLine($cx - 7.0, $cy - 5.0, $cx - 3.0, $cy - 5.0)
            $p.AddLine($cx - 3.0, $cy - 5.0, $cx - 1.0, $cy - 3.0)
            $p.AddLine($cx - 1.0, $cy - 3.0, $cx + 7.0, $cy - 3.0)
            $p.AddLine($cx + 7.0, $cy - 3.0, $cx + 7.0, $cy + 5.0)
            $p.CloseFigure()
            $g.DrawPath($pen, $p)
            $p.Dispose()
        }
        'archive' {
            $g.DrawRectangle($pen, $cx - 7.0, $cy - 5.0, 14.0, 10.0)
            $g.DrawLine($pen, $cx - 7.0, $cy - 1.5, $cx + 7.0, $cy - 1.5)
            $g.DrawLine($pen, $cx - 2.0, $cy + 2.0, $cx + 2.0, $cy + 2.0)
        }
        'power' {
            $g.DrawArc($pen, $cx - 6.5, $cy - 6.0, 13.0, 13.0, -55.0, 290.0)
            $g.DrawLine($pen, $cx, $cy - 8.5, $cx, $cy - 1.0)
        }
        'download' {
            $g.DrawLine($pen, $cx, $cy - 7.5, $cx, $cy + 2.0)
            $g.DrawLine($pen, $cx - 4.5, $cy - 2.5, $cx, $cy + 2.0)
            $g.DrawLine($pen, $cx + 4.5, $cy - 2.5, $cx, $cy + 2.0)
            $g.DrawLine($pen, $cx - 6.5, $cy + 6.5, $cx + 6.5, $cy + 6.5)
        }
        'cube' {
            $g.DrawRectangle($pen, $cx - 6.0, $cy - 1.0, 12.0, 7.0)
            $g.DrawLine($pen, $cx - 6.0, $cy - 1.0, $cx - 1.5, $cy - 6.5)
            $g.DrawLine($pen, $cx + 6.0, $cy - 1.0, $cx + 1.5, $cy - 6.5)
            $g.DrawLine($pen, $cx - 1.5, $cy - 6.5, $cx + 1.5, $cy - 6.5)
            $g.DrawLine($pen, $cx - 1.5, $cy - 6.5, $cx - 1.5, $cy - 0.5)
        }
    }
    $fill.Dispose()
}

function Draw-TopBar([Drawing.Graphics]$g) {
    $topRect = [Drawing.Rectangle]::new(0, 0, $script:W, 64)
    $tb = [Drawing.Drawing2D.LinearGradientBrush]::new(
        $topRect,
        [Drawing.Color]::FromArgb(150, 2, 1, 6),
        [Drawing.Color]::FromArgb(0, 2, 1, 6),
        [Drawing.Drawing2D.LinearGradientMode]::Vertical)
    $g.FillRectangle($tb, $topRect)
    $tb.Dispose()

    $logo = New-RoundPath 44 15 34 34 10
    $lb = [Drawing.Drawing2D.LinearGradientBrush]::new(
        [Drawing.Rectangle]::new(44, 15, 34, 34),
        $script:C.PinkHot,
        $script:C.Purple,
        [Drawing.Drawing2D.LinearGradientMode]::ForwardDiagonal)
    $g.FillPath($lb, $logo)
    $lb.Dispose()
    $lp = New-Pen $script:C.White 95 1.0
    $g.DrawPath($lp, $logo)
    $lp.Dispose()
    Draw-TextCenter $g 'A' $script:UI.FontLogo $script:Brushes.White ([Drawing.RectangleF]::new(44, 15, 34, 34))
    $logo.Dispose()

    $g.DrawString('AUGUSTUS PASTA', $script:UI.FontTopTitle, $script:Brushes.Text, 90, 15)
    $sub = New-Solid $script:C.PinkHot 190
    Draw-Tracked $g 'PRIVATE LAUNCHER' $script:UI.FontTopSub $sub 92 37 1.2
    $sub.Dispose()

    $vp = New-RoundPath 262 20 74 24 12
    $vfill = New-Solid $script:C.White 10
    $g.FillPath($vfill, $vp)
    $vfill.Dispose()
    $vpen = New-Pen $script:C.White 24 1.0
    $g.DrawPath($vpen, $vp)
    $vpen.Dispose()
    $g.DrawString('b4.23.5', $script:UI.FontVersion, $script:Brushes.Muted, 274, 27)
    $vp.Dispose()

    $minC = [Drawing.PointF]::new([single]($script:W - 100), [single]32)
    $clsC = [Drawing.PointF]::new([single]($script:W - 56), [single]32)
    $wpen = New-Pen $script:C.White 50 1.0
    $g.DrawEllipse($wpen, $minC.X - 15, $minC.Y - 15, 30.0, 30.0)
    $g.DrawEllipse($wpen, $clsC.X - 15, $clsC.Y - 15, 30.0, 30.0)
    $wpen.Dispose()
    $gpen = New-Pen $script:C.White 155 1.4
    $g.DrawLine($gpen, $minC.X - 5, $minC.Y, $minC.X + 5, $minC.Y)
    $g.DrawLine($gpen, $clsC.X - 4.5, $clsC.Y - 4.5, $clsC.X + 4.5, $clsC.Y + 4.5)
    $g.DrawLine($gpen, $clsC.X + 4.5, $clsC.Y - 4.5, $clsC.X - 4.5, $clsC.Y + 4.5)
    $gpen.Dispose()

    $lineRect = [Drawing.Rectangle]::new(0, 63, $script:W, 1)
    $hb = [Drawing.Drawing2D.LinearGradientBrush]::new($lineRect, [Drawing.Color]::Black, [Drawing.Color]::White, [Drawing.Drawing2D.LinearGradientMode]::Horizontal)
    $cb = [Drawing.Drawing2D.ColorBlend]::new(3)
    $cb.Positions = [single[]]@(0.0, 0.5, 1.0)
    $cb.Colors = [Drawing.Color[]]@((New-CA $script:C.Pink 0), (New-CA $script:C.Pink 110), (New-CA $script:C.Pink 0))
    $hb.InterpolationColors = $cb
    $g.FillRectangle($hb, $lineRect)
    $hb.Dispose()
}

function Draw-Heading([Drawing.Graphics]$g) {
    $ov = New-Solid $script:C.PinkHot 225
    Draw-Tracked $g 'OPEN AUGUSTUS PLUS   //   PRIVATE EDITION' $script:UI.FontOverline $ov 46 84 1.7
    $ov.Dispose()

    $p1 = New-TextPath 'AUGUSTUS' $script:UI.FamTitle 54 ([Drawing.FontStyle]::Bold) 42 94
    $b1 = $p1.GetBounds()
    $r1 = [Drawing.RectangleF]::new($b1.X - 6, $b1.Y - 6, $b1.Width + 12, $b1.Height + 12)
    $gb1 = [Drawing.Drawing2D.LinearGradientBrush]::new($r1, $script:C.PinkHot, $script:C.Cyan, [Drawing.Drawing2D.LinearGradientMode]::Horizontal)
    $cb1 = [Drawing.Drawing2D.ColorBlend]::new(4)
    $cb1.Positions = [single[]]@(0.0, 0.33, 0.66, 1.0)
    $cb1.Colors = [Drawing.Color[]]@($script:C.PinkHot, $script:C.Pink, $script:C.Magenta, $script:C.Cyan)
    $gb1.InterpolationColors = $cb1
    $w1 = New-Pen $script:C.Pink 16 14
    $g.DrawPath($w1, $p1); $w1.Dispose()
    $w2 = New-Pen $script:C.Magenta 28 7
    $g.DrawPath($w2, $p1); $w2.Dispose()
    $w3 = New-Pen $script:C.PinkHot 40 3
    $g.DrawPath($w3, $p1); $w3.Dispose()
    $g.FillPath($gb1, $p1)
    $gb1.Dispose()
    $p1.Dispose()

    $p2 = New-TextPath 'PASTA' $script:UI.FamTitle 54 ([Drawing.FontStyle]::Bold) 42 148
    $b2 = $p2.GetBounds()
    $r2 = [Drawing.RectangleF]::new($b2.X - 4, $b2.Y - 4, $b2.Width + 8, $b2.Height + 8)
    $pastaFill = New-Solid $script:C.Black 70
    $g.FillPath($pastaFill, $p2)
    $pastaFill.Dispose()
    $w4 = New-Pen $script:C.Cyan 22 14
    $g.DrawPath($w4, $p2); $w4.Dispose()
    $w5 = New-Pen $script:C.Pink 38 6
    $g.DrawPath($w5, $p2); $w5.Dispose()
    $gb2 = [Drawing.Drawing2D.LinearGradientBrush]::new($r2, $script:C.Cyan, $script:C.PinkHot, [Drawing.Drawing2D.LinearGradientMode]::Horizontal)
    $pen2 = [Drawing.Pen]::new($gb2, 2.2)
    $pen2.LineJoin = [Drawing.Drawing2D.LineJoin]::Round
    $g.DrawPath($pen2, $p2)
    $pen2.Dispose()
    $gb2.Dispose()
    $p2.Dispose()

    $g.DrawString('One place for configs, settings, cosmetics and logs.', $script:UI.FontSubtitle, $script:Brushes.Muted, 46, 206)

    $dRect = [Drawing.Rectangle]::new(44, 240, 660, 1)
    $db = [Drawing.Drawing2D.LinearGradientBrush]::new($dRect, $script:C.Pink, $script:C.Purple, [Drawing.Drawing2D.LinearGradientMode]::Horizontal)
    $cb = [Drawing.Drawing2D.ColorBlend]::new(3)
    $cb.Positions = [single[]]@(0.0, 0.3, 1.0)
    $cb.Colors = [Drawing.Color[]]@((New-CA $script:C.Pink 155), (New-CA $script:C.Purple 85), (New-CA $script:C.Purple 0))
    $db.InterpolationColors = $cb
    $g.FillRectangle($db, $dRect)
    $db.Dispose()

    $tp = New-Pen $script:C.PinkHot 230 2.0
    $g.DrawLine($tp, 44, 241.0, 76, 241.0)
    $g.DrawLine($tp, 80, 241.0, 84, 241.0)
    $tp.Dispose()
}

function Draw-ButtonsBase([Drawing.Graphics]$g) {
    foreach ($b in $script:Buttons) {
        $g.FillPath($b.FillBrush, $b.Path)
        $g.DrawPath($b.BorderPen, $b.Path)

        $tile = New-RoundPath ([single]($b.X + 11)) ([single]($b.Y + 8)) 34 34 10
        $g.FillPath($b.IconBrush, $tile)
        $tpen = New-Pen $b.Accent 60 1.0
        $g.DrawPath($tpen, $tile)
        $tpen.Dispose()
        $tile.Dispose()

        Draw-Icon $g $b.Icon ([single]($b.X + 28)) ([single]($b.Y + 25)) $b.IconPen $b.Accent

        $g.DrawString($b.Label, $script:UI.FontBtnLabel, $script:Brushes.Text, [single]($b.X + 58), [single]($b.Y + 6))
        $g.DrawString($b.Sub, $script:UI.FontBtnSub, $script:Brushes.Muted, [single]($b.X + 58), [single]($b.Y + 27))

        $chx = [single]($b.X + 632)
        $chy = [single]($b.Y + 25)
        $g.DrawLine($b.ChevronPen, $chx, $chy - 5, $chx + 5, $chy)
        $g.DrawLine($b.ChevronPen, $chx + 5, $chy, $chx, $chy + 5)
    }
}

function Draw-CardBase([Drawing.Graphics]$g) {
    $cx = 728
    $cy = 90
    $cw = 328
    $ch = 546

    for ($i = 3; $i -ge 1; $i--) {
        $sh = New-RoundPath ([single]($cx - $i)) ([single]($cy + 6 + $i)) ([single]($cw + 2 * $i)) ([single]($ch + 2 * $i)) ([single](18 + $i))
        $sb = New-Solid $script:C.Black (18 + $i * 8)
        $g.FillPath($sb, $sh)
        $sb.Dispose()
        $sh.Dispose()
    }

    $card = New-RoundPath $cx $cy $cw $ch 18
    $fill = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(168, 7, 3, 16))
    $g.FillPath($fill, $card)
    $fill.Dispose()

    $sheenRect = [Drawing.Rectangle]::new($cx + 2, $cy + 2, $cw - 4, 70)
    $sheen = [Drawing.Drawing2D.LinearGradientBrush]::new(
        $sheenRect,
        [Drawing.Color]::FromArgb(18, 255, 255, 255),
        [Drawing.Color]::FromArgb(0, 255, 255, 255),
        [Drawing.Drawing2D.LinearGradientMode]::Vertical)
    $g.SetClip($card)
    $g.FillRectangle($sheen, $sheenRect)
    $g.ResetClip()
    $sheen.Dispose()

    $border = New-Pen $script:C.White 26 1.0
    $g.DrawPath($border, $card)
    $border.Dispose()

    $pinkPen = New-Pen $script:C.PinkHot 170 1.4
    $g.DrawLine($pinkPen, $cx + 18, $cy + 6, $cx + 44, $cy + 6)
    $g.DrawLine($pinkPen, $cx + 6, $cy + 18, $cx + 6, $cy + 44)
    $pinkPen.Dispose()
    $cyanPen = New-Pen $script:C.Cyan 150 1.4
    $g.DrawLine($cyanPen, $cx + $cw - 44, $cy + $ch - 6, $cx + $cw - 18, $cy + $ch - 6)
    $g.DrawLine($cyanPen, $cx + $cw - 6, $cy + $ch - 44, $cx + $cw - 6, $cy + $ch - 18)
    $cyanPen.Dispose()

    $hp = New-Solid $script:C.PinkHot 230
    Draw-Tracked $g 'SYSTEM CHECK' $script:UI.FontCardHead $hp 756 110 1.6
    $hp.Dispose()
    $g.DrawString('v4.23.5', $script:UI.FontVersion, $script:Brushes.Dim, 982, 113)

    $hRect = [Drawing.Rectangle]::new(756, 133, 272, 1)
    $hBr = [Drawing.Drawing2D.LinearGradientBrush]::new($hRect, (New-CA $script:C.Pink 120), (New-CA $script:C.Cyan 18), [Drawing.Drawing2D.LinearGradientMode]::Horizontal)
    $g.FillRectangle($hBr, $hRect)
    $hBr.Dispose()

    $rows = @(
        @{ Label = 'JAVA RUNTIME'; Y = 158 },
        @{ Label = 'CLIENT JAR';   Y = 220 },
        @{ Label = 'DATA FOLDER';  Y = 282 },
        @{ Label = 'CLIENT LOGS';  Y = 344 },
        @{ Label = 'LAST LAUNCH';  Y = 406 }
    )
    $sepPen = New-Pen $script:C.White 10 1.0
    foreach ($r in $rows) {
        Draw-Tracked $g $r.Label $script:UI.FontRowLabel $script:Brushes.Muted 756 $r.Y 1.4
        $g.DrawLine($sepPen, 756, $r.Y + 49, 1028, $r.Y + 49)
    }
    $sepPen.Dispose()

    $g.DrawString('All client data is stored inside', $script:UI.FontTiny, $script:Brushes.Muted, 756, 486)
    $g.DrawString('the Augustus By Fun pan4ur folder.', $script:UI.FontTiny, $script:Brushes.Muted, 756, 499)

    $bar = New-RoundPath 756 522 272 3 1.5
    $barBr = [Drawing.Drawing2D.LinearGradientBrush]::new(
        [Drawing.Rectangle]::new(756, 522, 272, 3),
        $script:C.Pink,
        $script:C.Cyan,
        [Drawing.Drawing2D.LinearGradientMode]::Horizontal)
    $g.FillPath($barBr, $bar)
    $barBr.Dispose()
    $bar.Dispose()

    $card.Dispose()
}

function Draw-BottomBase([Drawing.Graphics]$g) {
    $lRect = [Drawing.Rectangle]::new(44, 672, 1012, 1)
    $lb = [Drawing.Drawing2D.LinearGradientBrush]::new($lRect, $script:C.Pink, $script:C.Cyan, [Drawing.Drawing2D.LinearGradientMode]::Horizontal)
    $cb = [Drawing.Drawing2D.ColorBlend]::new(3)
    $cb.Positions = [single[]]@(0.0, 0.55, 1.0)
    $cb.Colors = [Drawing.Color[]]@((New-CA $script:C.Pink 80), (New-CA $script:C.White 16), (New-CA $script:C.Cyan 70))
    $lb.InterpolationColors = $cb
    $g.FillRectangle($lb, $lRect)
    $lb.Dispose()

    Draw-TextRight $g 'AUGUSTUS PASTA  //  PRIVATE EDITION' $script:UI.FontTiny $script:Brushes.Dim 938 681
}

function Draw-Chrome([Drawing.Graphics]$g) {
    $p1 = New-Pen $script:C.Pink 55 1.0
    $g.DrawLine($p1, 0.5, 0.5, [single]$script:W - 0.5, 0.5)
    $g.DrawLine($p1, 0.5, 0.5, 0.5, [single]$script:H - 0.5)
    $p1.Dispose()
    $p2 = New-Pen $script:C.Cyan 42 1.0
    $g.DrawLine($p2, [single]$script:W - 0.5, 0.5, [single]$script:W - 0.5, [single]$script:H - 0.5)
    $g.DrawLine($p2, 0.5, [single]$script:H - 0.5, [single]$script:W - 0.5, [single]$script:H - 0.5)
    $p2.Dispose()

    $t1 = New-Pen $script:C.PinkHot 190 1.6
    $g.DrawLine($t1, 0, 14, 0, 0)
    $g.DrawLine($t1, 0, 0, 14, 0)
    $t1.Dispose()
    $t2 = New-Pen $script:C.Cyan 170 1.6
    $g.DrawLine($t2, $script:W, $script:H - 14, $script:W, $script:H)
    $g.DrawLine($t2, $script:W, $script:H, $script:W - 14, $script:H)
    $t2.Dispose()
}

function Build-StaticLayer {
    $bmp = [Drawing.Bitmap]::new($script:W, $script:H, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    Set-GQ $g
    Draw-TopBar $g
    Draw-Heading $g
    Draw-ButtonsBase $g
    Draw-CardBase $g
    Draw-BottomBase $g
    Draw-Chrome $g
    $g.Dispose()
    return $bmp
}

# ============================================================
#  Dynamic values layer
# ============================================================
function Build-ValuesLayer {
    $bmp = [Drawing.Bitmap]::new($script:W, $script:H, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    Set-GQ $g

    if ($script:JavaExe) {
        $g.DrawString('JAVA 8', $script:UI.FontRowValue, $script:Brushes.Green, 756, 171)
        if ($script:JavaExe -eq $script:BundledJava) {
            $g.DrawString('bundled runtime  .  Temurin 8', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 191)
        } else {
            $g.DrawString((Shorten-JavaHome $script:JavaExe), $script:UI.FontRowSub, $script:Brushes.Muted, 756, 191)
        }
    } else {
        $g.DrawString('NOT FOUND', $script:UI.FontRowValue, $script:Brushes.Red, 756, 171)
        $g.DrawString('Install JRE 8 or set JAVA8_HOME', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 191)
    }

    if ($script:JarExists) {
        $g.DrawString(($script:JarSizeMb.ToString() + ' MB'), $script:UI.FontRowValue, $script:Brushes.Text, 756, 233)
        $g.DrawString($script:JarDate, $script:UI.FontRowSub, $script:Brushes.Muted, 756, 253)
    } else {
        $g.DrawString('NOT BUILT', $script:UI.FontRowValue, $script:Brushes.Red, 756, 233)
        if ($script:Portable) {
            $g.DrawString('Reinstall the launcher package', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 253)
        } else {
            $g.DrawString('Use Rebuild and Launch', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 253)
        }
    }

    if ([IO.Directory]::Exists($script:DataDir)) {
        $g.DrawString('Augustus By Fun pan4ur', $script:UI.FontRowValue, $script:Brushes.Cyan, 756, 295)
        $g.DrawString('configs . settings . logs', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 315)
    } else {
        $g.DrawString('MISSING', $script:UI.FontRowValue, $script:Brushes.Red, 756, 295)
        $g.DrawString('Created automatically on launch', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 315)
    }

    if ($script:LogCount -gt 0) {
        $g.DrawString(($script:LogCount.ToString() + ' FILES'), $script:UI.FontRowValue, $script:Brushes.Text, 756, 357)
        if ($script:LogLatest) {
            $g.DrawString(('latest.log updated ' + $script:LogLatest), $script:UI.FontRowSub, $script:Brushes.Muted, 756, 377)
        } else {
            $g.DrawString('stored in the data folder', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 377)
        }
    } else {
        $g.DrawString('NO LOGS YET', $script:UI.FontRowValue, $script:Brushes.Dim, 756, 357)
        $g.DrawString('stored in the data folder', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 377)
    }

    if ($script:LastLaunch) {
        $g.DrawString($script:LastLaunch, $script:UI.FontRowValue, $script:Brushes.Text, 756, 419)
    } else {
        $g.DrawString('NOT YET', $script:UI.FontRowValue, $script:Brushes.Dim, 756, 419)
    }
    $g.DrawString('working directory = data folder', $script:UI.FontRowSub, $script:Brushes.Muted, 756, 439)

    $ps = Get-PillState
    $pill = New-RoundPath 756 560 272 48 24
    $pf = New-Solid $ps.Color 20
    $g.FillPath($pf, $pill)
    $pf.Dispose()
    $pp = New-Pen $ps.Color 115 1.2
    $g.DrawPath($pp, $pill)
    $pp.Dispose()
    $pt = New-Solid $ps.Color 255
    Draw-TextCenter $g $ps.Text $script:UI.FontPill $pt ([Drawing.RectangleF]::new(794, 560, 224, 48))
    $pt.Dispose()
    $pill.Dispose()

    $statusBrush = $script:Brushes.Muted
    if ($script:StatusKind -eq 'ok') { $statusBrush = $script:Brushes.Text }
    elseif ($script:StatusKind -eq 'err') { $statusBrush = $script:Brushes.Red }
    elseif ($script:StatusKind -eq 'warn') { $statusBrush = $script:Brushes.Amber }
    elseif ($script:StatusKind -eq 'busy') { $statusBrush = $script:Brushes.Cyan }
    $g.DrawString((Limit-Text $script:StatusText 132), $script:UI.FontStatus, $statusBrush, 64, 679)

    $g.Dispose()
    return $bmp
}

# ============================================================
#  Live drawing
# ============================================================
function Get-StatusColor {
    switch ($script:StatusKind) {
        'ok'   { return $script:C.Green }
        'err'  { return $script:C.Red }
        'warn' { return $script:C.Amber }
        'busy' { return $script:C.Cyan }
        default { return $script:C.Muted }
    }
}

function Draw-Particles([Drawing.Graphics]$g, [double]$tMs) {
    $t = $tMs / 1000.0
    foreach ($p in $script:Particles) {
        $x = $p.X + [Math]::Sin($t * 0.55 + $p.Phase) * 9
        $y = (($p.Y - $t * $p.Spd) % $script:H + $script:H) % $script:H
        $r = $p.R
        $g.FillEllipse($script:UI.ParticleHalo[$p.Ci], [single]($x - $r * 3), [single]($y - $r * 3), [single]($r * 6), [single]($r * 6))
        $g.FillEllipse($script:UI.ParticleCore[$p.Ci], [single]($x - $r), [single]($y - $r), [single]($r * 2), [single]($r * 2))
    }
}

function Test-PointCircle($pt, [Drawing.PointF]$center, [double]$r) {
    $dx = $pt.X - $center.X
    $dy = $pt.Y - $center.Y
    return (($dx * $dx + $dy * $dy) -le ($r * $r))
}

function Test-ButtonEnabled($b) {
    $taskIds = @('launch', 'rebuild', 'runclient')
    if ($script:Busy -and ($taskIds -contains $b.Id)) { return $false }
    if ($b.Id -eq 'launch' -and (-not $script:JavaExe -or -not $script:JarExists)) { return $false }
    return $true
}

function Draw-ButtonHover([Drawing.Graphics]$g) {
    if (-not $script:UI.DisabledBrush) { $script:UI.DisabledBrush = New-Solid $script:C.Black 120 }
    foreach ($b in $script:Buttons) {
        if (-not (Test-ButtonEnabled $b)) {
            $g.FillPath($script:UI.DisabledBrush, $b.Path)
            continue
        }
        if ($b.Hover -lt 0.5) { continue }
        $g.DrawPath($b.GlowPens[0], $b.Path)
        $g.DrawPath($b.GlowPens[1], $b.Path)
        $g.DrawPath($b.GlowPens[2], $b.Path)
        $g.FillPath($b.HoverBrush, $b.Path)
        $g.DrawPath($b.BorderHot, $b.Path)
        $bar = New-Solid $b.Accent 225
        $g.FillRectangle($bar, [single]($b.X + 2), [single]($b.Y + 12), 3.0, 26.0)
        $bar.Dispose()
        $chx = [single]($b.X + 632)
        $chy = [single]($b.Y + 25)
        $g.DrawLine($b.ChevronHot, $chx, $chy - 5, $chx + 5, $chy)
        $g.DrawLine($b.ChevronHot, $chx + 5, $chy, $chx, $chy + 5)
    }
}

function Draw-LiveBits([Drawing.Graphics]$g, [double]$tMs) {
    $t = $tMs / 1000.0
    $pulse = ([Math]::Sin($t * 2.4) + 1.0) / 2.0

    if (-not $script:UI.LightHalo) {
        $script:UI.LightHalo = New-Solid $script:C.PinkHot 55
        $script:UI.WinHover = New-Solid $script:C.White 20
        $script:UI.CloseHover = New-Solid $script:C.Red 45
        $script:UI.DotHalo = New-Solid $script:C.Green 40
    }

    $lx = 44.0 + (($t * 55.0) % 1012.0)
    $g.FillEllipse($script:UI.LightHalo, [single]($lx - 9), 54.0, 18.0, 18.0)
    $g.FillEllipse($script:Brushes.PinkHot, [single]($lx - 2), 61.0, 4.0, 4.0)

    $ps = Get-PillState
    $dotX = 782.0
    $dotY = 584.0
    if ($script:Busy) {
        $ang = ($tMs * 0.26) % 360.0
        $sp = New-Pen $script:C.Amber 230 1.6
        $g.DrawArc($sp, [single]($dotX - 8), [single]($dotY - 8), 16.0, 16.0, [single]$ang, 245.0)
        $sp.Dispose()
        $core = New-Solid $script:C.Amber 220
        $g.FillEllipse($core, [single]($dotX - 2.2), [single]($dotY - 2.2), 4.4, 4.4)
        $core.Dispose()
    } else {
        $halo = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb([int](30 + 35 * $pulse), $ps.Color.R, $ps.Color.G, $ps.Color.B))
        $g.FillEllipse($halo, [single]($dotX - 7), [single]($dotY - 7), 14.0, 14.0)
        $halo.Dispose()
        $g.FillEllipse([Drawing.SolidBrush]::new($ps.Color), [single]($dotX - 3), [single]($dotY - 3), 6.0, 6.0)
    }

    $sc = Get-StatusColor
    $g.FillEllipse([Drawing.SolidBrush]::new($sc), 47.5, 684.5, 5.0, 5.0)

    $minC = [Drawing.PointF]::new([single]($script:W - 100), [single]32)
    $clsC = [Drawing.PointF]::new([single]($script:W - 56), [single]32)
    if (Test-PointCircle $script:Mouse $minC 16) {
        $g.FillEllipse($script:UI.WinHover, $minC.X - 15, $minC.Y - 15, 30.0, 30.0)
    }
    if (Test-PointCircle $script:Mouse $clsC 16) {
        $g.FillEllipse($script:UI.CloseHover, $clsC.X - 15, $clsC.Y - 15, 30.0, 30.0)
    }

    Draw-TextRight $g (Get-Date).ToString('HH:mm:ss') $script:UI.FontMono $script:Brushes.Muted 1056 679
}

function Draw-Frame([Drawing.Graphics]$g, [double]$tMs) {
    $g.DrawImageUnscaled($script:UI.Bg, 0, 0)
    Draw-Particles $g $tMs
    if ($script:UI.Static) { $g.DrawImageUnscaled($script:UI.Static, 0, 0) }
    if ($script:ValuesDirty -or $null -eq $script:UI.Values) {
        if ($script:UI.Values) { $script:UI.Values.Dispose() }
        $script:UI.Values = Build-ValuesLayer
        $script:ValuesDirty = $false
    }
    $g.DrawImageUnscaled($script:UI.Values, 0, 0)
    Draw-ButtonHover $g
    Draw-LiveBits $g $tMs
}

function Save-Frame([string]$path) {
    $bmp = [Drawing.Bitmap]::new($script:W, $script:H, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    Set-GQ $g
    Draw-Frame $g $script:NowMs
    $g.Dispose()
    $bmp.Save($path, [Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

# ============================================================
#  Actions
# ============================================================
function Invoke-Launch {
    if ($script:Busy) {
        Set-Status 'Another task is already running. Wait for it to finish.' 'warn'
        return
    }
    if (-not $script:JavaExe) {
        Set-Status 'Java 8 was not found. Install JRE 8 or set JAVA8_HOME.' 'err'
        return
    }
    if (-not $script:JarExists) {
        Set-Status 'Client jar is missing. Use Rebuild and Launch.' 'err'
        return
    }
    if ($script:GameProcess -and -not $script:GameProcess.HasExited) {
        Set-Status 'The client is already running.' 'warn'
        return
    }
    try {
        if (-not [IO.Directory]::Exists($script:DataDir)) {
            [void][IO.Directory]::CreateDirectory($script:DataDir)
        }
        $psi = [Diagnostics.ProcessStartInfo]::new()
        $psi.FileName = $script:JavaExe
        $psi.Arguments = '-Xmx2G -XX:+UseG1GC -jar "' + $script:JarPath + '"'
        $psi.WorkingDirectory = $script:DataDir
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $false
        $psi.RedirectStandardError = $false
        $script:GameProcess = [Diagnostics.Process]::Start($psi)
        $script:LastLaunch = (Get-Date).ToString('dd.MM  HH:mm')
        Set-Status ('Client started, PID ' + $script:GameProcess.Id + '. Data folder: Augustus By Fun pan4ur') 'ok'
    } catch {
        Set-Status ('Launch failed: ' + $_.Exception.Message) 'err'
    }
}

function Invoke-Rebuild {
    if ($script:Busy) {
        Set-Status 'Another task is already running. Wait for it to finish.' 'warn'
        return
    }
    if (-not [IO.File]::Exists($script:Gradle)) {
        Set-Status 'gradlew.bat was not found in the project folder.' 'err'
        return
    }
    if (-not [IO.File]::Exists($script:BuildBat)) {
        Set-Status 'build-client.bat was not found in the project folder.' 'err'
        return
    }
    try {
        $p = Start-Process -FilePath $script:BuildBat -WorkingDirectory $script:AppRoot -PassThru
        $script:TaskProcess = $p
        $script:TaskKind = 'build'
        $script:AfterBuildLaunch = $true
        $script:Busy = 'build'
        Set-Status 'Rebuilding client. A build console window will open.' 'busy'
    } catch {
        Set-Status ('Could not start the build: ' + $_.Exception.Message) 'err'
    }
}

function Invoke-RunClient {
    if ($script:Busy) {
        Set-Status 'Another task is already running. Wait for it to finish.' 'warn'
        return
    }
    if (-not [IO.File]::Exists($script:Gradle)) {
        Set-Status 'gradlew.bat was not found in the project folder.' 'err'
        return
    }
    try {
        $p = Start-Process -FilePath $env:ComSpec -ArgumentList '/c gradlew.bat runClient' -WorkingDirectory $script:AppRoot -PassThru
        $script:TaskProcess = $p
        $script:TaskKind = 'runclient'
        $script:Busy = 'runclient'
        Set-Status 'Gradle runClient started. A console window will open.' 'busy'
    } catch {
        Set-Status ('Could not start Gradle: ' + $_.Exception.Message) 'err'
    }
}

function Invoke-OpenData {
    try {
        if (-not [IO.Directory]::Exists($script:DataDir)) {
            [void][IO.Directory]::CreateDirectory($script:DataDir)
        }
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $script:DataDir + '"')
        Set-Status 'Opened the client data folder.' 'ok'
    } catch {
        Set-Status ('Could not open the data folder: ' + $_.Exception.Message) 'err'
    }
}

function Invoke-OpenJars {
    try {
        $dir = Split-Path -Parent $script:JarPath
        if (-not [IO.Directory]::Exists($dir)) {
            [void][IO.Directory]::CreateDirectory($dir)
        }
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $dir + '"')
        Set-Status 'Opened the jar folder.' 'ok'
    } catch {
        Set-Status ('Could not open the jar folder: ' + $_.Exception.Message) 'err'
    }
}

function Invoke-OpenJava {
    try {
        Start-Process 'https://adoptium.net/temurin/releases/?version=8&os=windows&arch=x64&package=jre'
        Set-Status 'Opened the Temurin 8 download page in your browser.' 'ok'
    } catch {
        Set-Status ('Could not open the browser: ' + $_.Exception.Message) 'err'
    }
}

function Invoke-OpenMinecraft {
    try {
        $mc = Join-Path $env:APPDATA '.minecraft'
        if (-not [IO.Directory]::Exists($mc)) {
            [void][IO.Directory]::CreateDirectory($mc)
        }
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $mc + '"')
        Set-Status 'Opened the Minecraft folder.' 'ok'
    } catch {
        Set-Status ('Could not open the Minecraft folder: ' + $_.Exception.Message) 'err'
    }
}

function Invoke-Exit {
    if ($script:Form) { $script:Form.Close() }
}

function Invoke-Button([string]$id) {
    switch ($id) {
        'launch'    { Invoke-Launch }
        'rebuild'   { Invoke-Rebuild }
        'runclient' { Invoke-RunClient }
        'java'      { Invoke-OpenJava }
        'mc'        { Invoke-OpenMinecraft }
        'data'      { Invoke-OpenData }
        'jars'      { Invoke-OpenJars }
        'exit'      { Invoke-Exit }
    }
}

function Tick-State {
    $script:NowMs = ([DateTime]::Now - $script:StartedAt).TotalMilliseconds

    if ($script:GameProcess) {
        try {
            if ($script:GameProcess.HasExited) {
                $code = $script:GameProcess.ExitCode
                $script:GameProcess.Dispose()
                $script:GameProcess = $null
                $kind = 'warn'
                if ($code -eq 0) { $kind = 'ok' }
                Set-Status ('Client closed with exit code ' + $code + '.') $kind
                Update-Assets
            }
        } catch {
            $script:GameProcess = $null
        }
    }

    if ($script:TaskProcess) {
        try {
            if ($script:TaskProcess.HasExited) {
                $code = $script:TaskProcess.ExitCode
                $kind = $script:TaskKind
                $script:TaskProcess.Dispose()
                $script:TaskProcess = $null
                $script:TaskKind = ''
                $script:Busy = ''
                if ($kind -eq 'build') {
                    Update-Assets
                    if ($code -eq 0) {
                        Set-Status 'Build completed. Launching client...' 'ok'
                        if ($script:AfterBuildLaunch) {
                            $script:AfterBuildLaunch = $false
                            Invoke-Launch
                        }
                    } else {
                        $script:AfterBuildLaunch = $false
                        Set-Status ('Build failed with exit code ' + $code + '. Check the build console.') 'err'
                    }
                } else {
                    Update-Assets
                    $k = 'warn'
                    if ($code -eq 0) { $k = 'ok' }
                    Set-Status ('Gradle runClient finished with exit code ' + $code + '.') $k
                }
            }
        } catch { }
    }
}

# ============================================================
#  Window icon and desktop shortcut
# ============================================================
function New-LogoBitmap([int]$size) {
    $bmp = [Drawing.Bitmap]::new($size, $size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    Set-GQ $g
    $pad = [single]($size * 0.05)
    $inner = [single]($size - 2 * $pad)
    $path = New-RoundPath $pad $pad $inner $inner ([single]($size * 0.23))
    $br = [Drawing.Drawing2D.LinearGradientBrush]::new(
        [Drawing.Rectangle]::new([int]$pad, [int]$pad, [int]$inner, [int]$inner),
        $script:C.PinkHot,
        $script:C.Purple,
        [Drawing.Drawing2D.LinearGradientMode]::ForwardDiagonal)
    $g.FillPath($br, $path)
    $br.Dispose()
    $pen = [Drawing.Pen]::new([Drawing.Color]::FromArgb(125, 255, 255, 255), [single]([Math]::Max(1.0, $size * 0.012)))
    $g.DrawPath($pen, $path)
    $pen.Dispose()
    $fam = Get-FontFamily 'Bahnschrift' 'Segoe UI'
    $font = [Drawing.Font]::new($fam, [single]($size * 0.6), [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel)
    $white = [Drawing.SolidBrush]::new([Drawing.Color]::White)
    Draw-TextCenter $g 'A' $font $white ([Drawing.RectangleF]::new(0, [single]($size * 0.02), [single]$size, [single]$size))
    $white.Dispose()
    $font.Dispose()
    $path.Dispose()
    $g.Dispose()
    return $bmp
}

function Write-IcoFromPng([string]$pngPath, [string]$icoPath) {
    $png = [IO.File]::ReadAllBytes($pngPath)
    $ms = [IO.MemoryStream]::new()
    $bw = [IO.BinaryWriter]::new($ms)
    $bw.Write([UInt16]0)
    $bw.Write([UInt16]1)
    $bw.Write([UInt16]1)
    $bw.Write([Byte]0)
    $bw.Write([Byte]0)
    $bw.Write([Byte]0)
    $bw.Write([Byte]0)
    $bw.Write([UInt16]1)
    $bw.Write([UInt16]32)
    $bw.Write([UInt32]$png.Length)
    $bw.Write([UInt32]22)
    $bw.Write($png)
    $bw.Flush()
    [IO.File]::WriteAllBytes($icoPath, $ms.ToArray())
    $bw.Dispose()
    $ms.Dispose()
}

function Ensure-IconFiles {
    try {
        if (-not [IO.File]::Exists($script:IconPng)) {
            $bmp = New-LogoBitmap 256
            $bmp.Save($script:IconPng, [Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
        }
        if (-not [IO.File]::Exists($script:IconIco) -and [IO.File]::Exists($script:IconPng)) {
            Write-IcoFromPng $script:IconPng $script:IconIco
        }
    } catch { }
}

function Ensure-DesktopShortcut {
    try {
        $desktop = [Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory)
        $lnkPath = Join-Path $desktop 'Augustus Pasta.lnk'
        if ([IO.File]::Exists($lnkPath)) { return }
        $vbs = Join-Path $script:AppRoot 'AugustusPasta.vbs'
        if (-not [IO.File]::Exists($vbs)) { return }
        $ws = New-Object -ComObject WScript.Shell
        $lnk = $ws.CreateShortcut($lnkPath)
        $lnk.TargetPath = Join-Path $env:SystemRoot 'System32\wscript.exe'
        $lnk.Arguments = '"' + $vbs + '"'
        $lnk.WorkingDirectory = $script:AppRoot
        if ([IO.File]::Exists($script:IconIco)) { $lnk.IconLocation = $script:IconIco + ',0' }
        $lnk.Description = 'Augustus Pasta - OpenAugustus Plus launcher'
        $lnk.WindowStyle = 1
        $lnk.Save()
    } catch { }
}

function Set-FormIcon($form) {
    try {
        if (-not [IO.File]::Exists($script:IconPng)) { return }
        $src = [Drawing.Image]::FromFile($script:IconPng)
        $bmp = [Drawing.Bitmap]::new(32, 32, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.DrawImage($src, 0, 0, 32, 32)
        $g.Dispose()
        $src.Dispose()
        $script:FormIcon = [Drawing.Icon]::FromHandle($bmp.GetHicon())
        $script:FormIconBmp = $bmp
        $form.Icon = $script:FormIcon
    } catch { }
}

# ============================================================
#  Window
# ============================================================
function Show-Launcher {
    $script:Form = [Windows.Forms.Form]::new()
    $form = $script:Form
    $form.Text = 'Augustus Pasta'
    $form.FormBorderStyle = [Windows.Forms.FormBorderStyle]::None
    $form.StartPosition = [Windows.Forms.FormStartPosition]::CenterScreen
    $form.ClientSize = [Drawing.Size]::new($script:W, $script:H)
    $form.BackColor = [Drawing.Color]::Black
    $form.ShowInTaskbar = $true
    $form.KeyPreview = $true
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.TopMost = $false
    $form.Opacity = 0.0
    try {
        $prop = [Windows.Forms.Control].GetProperty('DoubleBuffered', [Reflection.BindingFlags]'Instance,NonPublic')
        $prop.SetValue($form, $true)
    } catch { }

    Set-FormIcon $form

    $script:PaintError = $false
    $form.Add_Paint({
        param($s, $e)
        try {
            Draw-Frame $e.Graphics $script:NowMs
        } catch {
            if (-not $script:PaintError) {
                $script:PaintError = $true
                try {
                    Add-Content -Path (Join-Path $script:AppRoot 'launcher-error.log') -Value ('PAINT: ' + $_.Exception.ToString())
                } catch { }
            }
        }
    })

    $form.Add_MouseMove({
        param($s, $e)
        if ($script:Dragging) {
            $pt = [Windows.Forms.Cursor]::Position
            $script:Form.Location = [Drawing.Point]::new($pt.X - $script:DragOffset.X, $pt.Y - $script:DragOffset.Y)
            return
        }
        $script:Mouse = $e.Location
        $hover = ''
        foreach ($b in $script:Buttons) {
            if ($b.Rect.Contains($e.Location)) { $hover = $b.Id; break }
        }
        if ($hover -ne $script:HoverId) {
            foreach ($b in $script:Buttons) { $b.Hover = 0.0 }
            if ($hover -ne '') {
                foreach ($b in $script:Buttons) {
                    if ($b.Id -eq $hover) { $b.Hover = 1.0 }
                }
            }
            $script:HoverId = $hover
        }
        $cursor = [Windows.Forms.Cursors]::Default
        if ($hover -ne '') {
            $cursor = [Windows.Forms.Cursors]::Hand
        } elseif ($e.Y -le 64) {
            $minC = [Drawing.PointF]::new([single]($script:W - 100), [single]32)
            $clsC = [Drawing.PointF]::new([single]($script:W - 56), [single]32)
            if ((Test-PointCircle $e.Location $minC 16) -or (Test-PointCircle $e.Location $clsC 16)) {
                $cursor = [Windows.Forms.Cursors]::Hand
            } else {
                $cursor = [Windows.Forms.Cursors]::SizeAll
            }
        }
        $script:Form.Cursor = $cursor
    })

    $form.Add_MouseDown({
        param($s, $e)
        if ($e.Button -ne [Windows.Forms.MouseButtons]::Left) { return }
        $minC = [Drawing.PointF]::new([single]($script:W - 100), [single]32)
        $clsC = [Drawing.PointF]::new([single]($script:W - 56), [single]32)
        if (Test-PointCircle $e.Location $clsC 16) {
            $script:Form.Close()
            return
        }
        if (Test-PointCircle $e.Location $minC 16) {
            $script:Form.WindowState = [Windows.Forms.FormWindowState]::Minimized
            return
        }
        if ($e.Y -le 64) {
            $script:Dragging = $true
            $script:DragOffset = $e.Location
            return
        }
        foreach ($b in $script:Buttons) {
            if ($b.Rect.Contains($e.Location)) {
                $script:PressedId = $b.Id
                return
            }
        }
    })

    $form.Add_MouseUp({
        param($s, $e)
        if ($e.Button -ne [Windows.Forms.MouseButtons]::Left) { return }
        if ($script:Dragging) {
            $script:Dragging = $false
            return
        }
        $id = $script:PressedId
        $script:PressedId = ''
        if ([string]::IsNullOrEmpty($id)) { return }
        foreach ($b in $script:Buttons) {
            if ($b.Id -eq $id -and $b.Rect.Contains($e.Location)) {
                if (Test-ButtonEnabled $b) {
                    Invoke-Button $b.Id
                } else {
                    Set-Status 'This action is not available right now.' 'warn'
                }
            }
        }
    })

    $form.Add_MouseLeave({
        $script:Mouse = [Drawing.Point]::new(-1, -1)
        $script:HoverId = ''
        foreach ($b in $script:Buttons) { $b.Hover = 0.0 }
    })

    $form.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq [Windows.Forms.Keys]::Escape) {
            $script:Form.Close()
        } elseif ($e.KeyCode -eq [Windows.Forms.Keys]::F5) {
            Update-Assets
            Set-Status 'Status refreshed.' 'ok'
        }
    })

    $script:Timer = [Windows.Forms.Timer]::new()
    $script:Timer.Interval = 40
    $script:Timer.Add_Tick({
        Tick-State
        if ($script:Form.Opacity -lt 1.0) {
            $op = $script:Form.Opacity + 0.07
            if ($op -gt 1.0) { $op = 1.0 }
            $script:Form.Opacity = $op
        }
        $script:Form.Invalidate()
        if ($script:SmokeMode) {
            $script:SmokeTicks++
            if ($script:SmokeTicks -eq 22) {
                try { Save-Frame (Join-Path $script:AppRoot 'launcher-smoke.png') } catch { }
            }
            if ($script:SmokeTicks -ge 30) {
                $script:Form.Close()
            }
        }
    })
    $script:Timer.Start()

    $form.Add_FormClosed({
        try { $script:Timer.Stop() } catch { }
        try { $script:Timer.Dispose() } catch { }
    })
}

# ============================================================
#  Entry point
# ============================================================
try {
    $script:Perf = [Diagnostics.Stopwatch]::StartNew()
    $script:ForceArt = [bool]$Preview
    Initialize-Ui
    if ($Preview) { Write-Output ('PERF ui=' + $script:Perf.ElapsedMilliseconds) }
    Ensure-IconFiles
    [void][IO.Directory]::CreateDirectory($script:DataDir)
    Initialize-Particles
    $script:JavaExe = Find-Java8
    if ($Preview) { Write-Output ('PERF java=' + $script:Perf.ElapsedMilliseconds) }
    Update-Assets

    if ($script:JavaExe) {
        if ($script:JavaExe -eq $script:BundledJava) {
            Set-Status 'Ready. Bundled Java 8 runtime loaded. Press LAUNCH CLIENT to play.' 'ok'
        } else {
            Set-Status 'Ready. Java 8 detected. All client data lives in the new folder.' 'ok'
        }
    } else {
        Set-Status 'Java 8 was not found. Use GET JAVA 8, or install JRE 8.' 'err'
    }

    if ($Preview) {
        foreach ($btn in $script:Buttons) {
            if ($btn.Id -eq 'launch') { $btn.Hover = 1.0 }
        }

        $script:NowMs = 2400
        $out = $PreviewPath
        if ([string]::IsNullOrWhiteSpace($out)) {
            $out = Join-Path $script:AppRoot 'launcher-preview.png'
        }
        Save-Frame $out
        Write-Output ('PERF frame=' + $script:Perf.ElapsedMilliseconds)
        Write-Output ('Preview saved: ' + $out)
        exit 0
    }

    $script:SmokeMode = [bool]$SmokeTest
    $script:SmokeTicks = 0
    if (-not $script:SmokeMode) { Ensure-DesktopShortcut }

    Show-Launcher
    [Windows.Forms.Application]::Run($script:Form)
    $script:ExitCode = 0
} catch {
    try {
        $detail = (Get-Date).ToString('s') + '  ' + $_.Exception.ToString() + "`r`n" + $_.ScriptStackTrace + "`r`n" + $_.InvocationInfo.PositionMessage
        Add-Content -Path (Join-Path $script:AppRoot 'launcher-error.log') -Value $detail
    } catch { }
    try {
        [Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Augustus Pasta') | Out-Null
    } catch { }
    $script:ExitCode = 1
}

exit $script:ExitCode
