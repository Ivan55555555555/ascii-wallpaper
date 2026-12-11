<# :
@echo off
set "SELF=%~f0"
set "IMG=%~1"
powershell -NoProfile -STA -ExecutionPolicy Bypass -Command "iex (Get-Content -LiteralPath $env:SELF -Raw -Encoding UTF8)"
if errorlevel 1 pause
exit /b
#>
$mode = $args[0]; $argImg = $args[1]
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -Namespace W -Name Api -MemberDefinition '
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool SystemParametersInfo(int a, int b, string c, int d);'
[void][W.Api]::SetProcessDPIAware()

$dir = Join-Path $env:LOCALAPPDATA 'AsciiWallpaper'
[void](New-Item $dir -ItemType Directory -Force)
$app = Join-Path $dir 'ascii.ps1'
$cfgFile = Join-Path $dir 'settings.json'
$oldFile = Join-Path $dir 'previous.json'
$reg = 'HKCU:\Control Panel\Desktop'
$menuKey = 'HKCU:\Software\Classes\SystemFileAssociations\image\shell\AsciiWallpaper'

$cfg = @{ style=0; chars=0; name='ASCII'; size=10; bg=-16777216; edges=$false; auto=$true
          bright=0; contrast=100; multi=$false; slide=$false; folder=''; minutes=60; menu=$false; fps=10; secs=10; fit=1; fg=-16725761 }
if (Test-Path $cfgFile) {
  (Get-Content $cfgFile -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $cfg[$_.Name] = $_.Value }
}

function Grad($u, $a, $b) {
  @(($a[0] + ($b[0] - $a[0]) * $u), ($a[1] + ($b[1] - $a[1]) * $u), ($a[2] + ($b[2] - $a[2]) * $u))
}

function Render-Area($g, $file, $area) {
  try { $bytes = [IO.File]::ReadAllBytes($file) }
  catch { $bytes = [IO.File]::ReadAllBytes('\\?\' + $file) }
  $ms = New-Object IO.MemoryStream (, $bytes)
  $img = [Drawing.Image]::FromStream($ms)
  if ($img.PropertyIdList -contains 274) {
    switch ($img.GetPropertyItem(274).Value[0]) {
      3 { $img.RotateFlip('Rotate180FlipNone') }
      6 { $img.RotateFlip('Rotate90FlipNone') }
      8 { $img.RotateFlip('Rotate270FlipNone') }
    }
  }
  $size = [int]$cfg.size
  $cw = $size * 0.55
  $cols = [int][Math]::Ceiling($area.Width / $cw)
  $rows = [int][Math]::Ceiling($area.Height / $size)
  $braille = $cfg.chars -eq 3
  $nx = $cols; $ny = $rows
  if ($braille) { $nx = $cols * 2; $ny = $rows * 4 }

  $k = [Math]::Max($area.Width / $img.Width, $area.Height / $img.Height)
  $sw = $area.Width / $k; $sh = $area.Height / $k
  $small = New-Object Drawing.Bitmap $nx, $ny
  $sg = [Drawing.Graphics]::FromImage($small)
  $sg.InterpolationMode = 'HighQualityBicubic'
  $from = New-Object Drawing.RectangleF((($img.Width - $sw) / 2), (($img.Height - $sh) / 2), $sw, $sh)
  if ($cfg.fit -ge 1) { $from = New-Object Drawing.RectangleF(0, 0, $img.Width, $img.Height) }
  if ($cfg.fit -eq 2) {
    $m = [Math]::Min($area.Width / $img.Width, $area.Height / $img.Height)
    $gw = $img.Width * $m * $nx / $area.Width; $gh = $img.Height * $m * $ny / $area.Height
    $to = New-Object Drawing.RectangleF((($nx - $gw) / 2), (($ny - $gh) / 2), $gw, $gh)
  }
  $to = New-Object Drawing.RectangleF(0, 0, $nx, $ny)
  $sg.DrawImage($img, $to, $from, [Drawing.GraphicsUnit]::Pixel)
  $sg.Dispose(); $img.Dispose(); $ms.Dispose()

  $px = New-Object 'int[]' ($nx * $ny)
  $lm = New-Object 'double[]' ($nx * $ny)
  $hist = New-Object 'int[]' 256
  for ($y = 0; $y -lt $ny; $y++) {
    for ($x = 0; $x -lt $nx; $x++) {
      $p = $small.GetPixel($x, $y); $i = $y * $nx + $x
      $px[$i] = $p.ToArgb()
      $lm[$i] = 0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B
      $hist[[int][Math]::Floor($lm[$i])]++
    }
  }
  $small.Dispose()
  $lo = 0; $hi = 255
  if ($cfg.auto) {
    $cut = $nx * $ny * 0.02
    $sum = 0; while ($lo -lt 254 -and ($sum + $hist[$lo]) -le $cut) { $sum += $hist[$lo]; $lo++ }
    $sum = 0; while ($hi -gt $lo + 1 -and ($sum + $hist[$hi]) -le $cut) { $sum += $hist[$hi]; $hi-- }
  }
  $gain = 255 / [Math]::Max(1, $hi - $lo)
  for ($i = 0; $i -lt $lm.Length; $i++) {
    $v = (($lm[$i] - $lo) * $gain - 128) * $cfg.contrast / 100 + 128 + $cfg.bright
    $lm[$i] = [Math]::Max(0, [Math]::Min(255, $v))
  }

  $font = New-Object Drawing.Font('Consolas', $size, [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel)
  $fmt = [Drawing.StringFormat]::GenericTypographic
  $brushes = @{}
  $bayer = 0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5
  $word = [string]$cfg.name; if (-not $word.Trim()) { $word = 'ASCII' }
  $n = 0
  $sets = @{ 2 = '01'; 7 = 'ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ'; 8 = '0123456789ABCDEF'; 9 = '+-=*/<>%^~×÷≠≈∑√∞π' }
  $ramps = @{
    0 = ' .:-=+*#%@'
    1 = ' ' + [char]0x2591 + [char]0x2592 + [char]0x2593 + [char]0x2588
    5 = ' .`''^",:;Il!i><~+_-?][}{1)(|/tfjrxnuvczXYUJCLQ0OZmwqpdbkhao*#MW&8%B@$'
    6 = ' ' + [char]0xB7 + [char]0x2022 + [char]0x25CF
  }
  $rng = New-Object Random
  $rand = $sets.ContainsKey([int]$cfg.chars) -or $cfg.chars -eq 4
  $stepX = $cw; $stepY = $size
  if ($braille) { $stepX = $cw / 2; $stepY = $size / 4; $dot = [single][Math]::Max(1, $stepY * 0.8) }
  $g.SetClip($area)
  for ($y = 0; $y -lt $ny; $y++) {
    for ($x = 0; $x -lt $nx; $x++) {
      $i = $y * $nx + $x; $v = $lm[$i]; $ch = $null
      if ($cfg.edges -and -not $braille -and $x -gt 0 -and $y -gt 0 -and $x -lt $nx-1 -and $y -lt $ny-1) {
        $gx = $lm[$i+1] - $lm[$i-1]; $gy = $lm[$i+$nx] - $lm[$i-$nx]
        if ([Math]::Abs($gx) + [Math]::Abs($gy) -gt 90) {
          if ([Math]::Abs($gx) -gt 2 * [Math]::Abs($gy)) { $ch = '|' }
          elseif ([Math]::Abs($gy) -gt 2 * [Math]::Abs($gx)) { $ch = '-' }
          elseif ($gx * $gy -gt 0) { $ch = '/' } else { $ch = '\' }
        }
      }
      $edge = $null -ne $ch
      if (-not $edge) {
        if ($braille) { if ($v / 16 -le $bayer[($y % 4) * 4 + ($x % 4)] + 0.5) { continue } }
        elseif ($rand) {
          if ($v -lt 40) { continue }
          if ($cfg.chars -eq 4) { $ch = [string]$word[$n % $word.Length]; $n++ }
          else { $set = $sets[[int]$cfg.chars]; $ch = [string]$set[$rng.Next($set.Length)] }
        } else {
          $ramp = $ramps[[int]$cfg.chars]
          $ch = [string]$ramp[[int][Math]::Floor($v / 256 * $ramp.Length)]
          if ($ch -eq ' ') { continue }
        }
      }
      $t = 1.0
      if ($rand) { $t = 0.25 + 0.75 * $v / 255 }
      if ($edge) { $t = 1.0 }
      $u = $v / 255; $cc = $null
      switch ($cfg.style) {
        0 { $p = [Drawing.Color]::FromArgb($px[$i])
            $max = [Math]::Max(1, [Math]::Max($p.R, [Math]::Max($p.G, $p.B)))
            $f = [Math]::Min(1.8, 255 / $max) * $t
            $cr = $p.R * $f; $cg = $p.G * $f; $cb = $p.B * $f }
        1 { $cr = 0; $cg = 230 * $t; $cb = 90 * $t }
        2 { $cr = 255 * $t; $cg = 176 * $t; $cb = 0 }
        4 { $cc = Grad $u @(255,40,200) @(0,240,255) }
        5 { $cc = Grad $u @(30,90,255) @(220,245,255) }
        6 { if ($u -lt 0.5) { $cc = Grad ($u * 2) @(150,0,0) @(255,120,0) } else { $cc = Grad (($u - 0.5) * 2) @(255,120,0) @(255,255,180) } }
        7 { if ($u -lt 0.5) { $cc = Grad ($u * 2) @(80,0,140) @(255,80,60) } else { $cc = Grad (($u - 0.5) * 2) @(255,80,60) @(255,210,100) } }
        8 { $hh = $x / $nx * 6; $i6 = [int][Math]::Floor($hh); $f = $hh - $i6; $q = 1 - $f
            switch ($i6 % 6) {
              0 { $cc = @(1, $f, 0) } 1 { $cc = @($q, 1, 0) } 2 { $cc = @(0, 1, $f) }
              3 { $cc = @(0, $q, 1) } 4 { $cc = @($f, 0, 1) } default { $cc = @(1, 0, $q) }
            }
            $m = (0.4 + 0.6 * $u) * 255; $cc = @(($cc[0] * $m), ($cc[1] * $m), ($cc[2] * $m)) }
        9 { $cc = Grad $u @(112,66,20) @(255,240,192) }
        10 { $cc = Grad $u @(70,0,130) @(230,160,255) }
        11 { $p = [Drawing.Color]::FromArgb($cfg.fg); $m = 0.25 + 0.75 * $u; $cc = @(($p.R * $m), ($p.G * $m), ($p.B * $m)) }
        default { $cr = 235 * $t; $cg = 235 * $t; $cb = 235 * $t }
      }
      if ($cc) { $cr = $cc[0] * $t; $cg = $cc[1] * $t; $cb = $cc[2] * $t }
      $key = [Drawing.Color]::FromArgb([int]$cr, [int]$cg, [int]$cb).ToArgb()
      if (-not $brushes[$key]) { $brushes[$key] = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb($key)) }
      $xx = [single]($area.X + $x * $stepX); $yy = [single]($area.Y + $y * $stepY)
      if ($braille) { $g.FillEllipse($brushes[$key], $xx, $yy, $dot, $dot) }
      else { $g.DrawString($ch, $font, $brushes[$key], $xx, $yy, $fmt) }
    }
  }
  $g.ResetClip()
}

function New-Picture($files, $allScreens) {
  $screens = @([Windows.Forms.Screen]::PrimaryScreen)
  $total = $screens[0].Bounds
  if ($allScreens) {
    $screens = @([Windows.Forms.Screen]::AllScreens)
    $total = [Windows.Forms.SystemInformation]::VirtualScreen
  }
  $bmp = New-Object Drawing.Bitmap $total.Width, $total.Height
  $g = [Drawing.Graphics]::FromImage($bmp)
  $g.Clear([Drawing.Color]::FromArgb($cfg.bg))
  $g.TextRenderingHint = 'AntiAliasGridFit'
  for ($j = 0; $j -lt $screens.Count; $j++) {
    $b = $screens[$j].Bounds
    $area = New-Object Drawing.Rectangle(($b.X - $total.X), ($b.Y - $total.Y), $b.Width, $b.Height)
    if (-not $allScreens) { $area.X = 0; $area.Y = 0 }
    Render-Area $g $files[$j % $files.Count] $area
  }
  $g.Dispose()
  $bmp
}

function Apply-Wallpaper($path, $style, $tile) {
  Set-ItemProperty $reg WallpaperStyle $style
  Set-ItemProperty $reg TileWallpaper $tile
  if (-not [W.Api]::SystemParametersInfo(20, 0, $path, 3)) { throw 'Не удалось поставить обои' }
}

function Set-Ascii($files) {
  $bmp = New-Picture $files $cfg.multi
  $now = Get-ItemProperty $reg
  if (-not ([string]$now.WallPaper).StartsWith($dir)) {
    $copy = ''
    if ($now.WallPaper -and (Test-Path -LiteralPath $now.WallPaper)) {
      $copy = Join-Path $dir ('previous' + [IO.Path]::GetExtension($now.WallPaper))
      Copy-Item -LiteralPath $now.WallPaper $copy -Force
    }
    @{ path=$copy; style=$now.WallpaperStyle; tile=$now.TileWallpaper } | ConvertTo-Json | Set-Content $oldFile -Encoding UTF8
  }
  $out = Join-Path $dir 'wall_a.png'
  if ($now.WallPaper -eq $out) { $out = Join-Path $dir 'wall_b.png' }
  $bmp.Save($out, [Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  $st = '10'; if ($cfg.multi) { $st = '22' }
  Apply-Wallpaper $out $st '0'
}

function Get-Photos($folder) {
  @(Get-ChildItem -LiteralPath $folder -File | Where-Object { $_.Extension -match '^\.(jpe?g|png|bmp|gif)$' } | ForEach-Object FullName)
}

function Convert-Video($video) {
  $ff = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
  if (-not $ff) { throw 'Нужен ffmpeg. В PowerShell выполни: winget install Gyan.FFmpeg и перезапусти программу.' }
  $fr = Join-Path $dir 'frames_in'; $fo = Join-Path $dir 'frames_out'
  $mp4 = Join-Path $dir 'ascii_video.mp4'
  foreach ($d in $fr, $fo) {
    if (Test-Path $d) { Remove-Item $d -Recurse -Force }
    [void](New-Item $d -ItemType Directory)
  }
  $btns = @($form.Controls | Where-Object { $_ -is [Windows.Forms.Button] })
  foreach ($x in $btns) { $x.Enabled = $false }
  try {
    $status.Text = 'Извлекаю кадры...'; [Windows.Forms.Application]::DoEvents()
    & $ff -v error -y -i $video -t $cfg.secs -vf "fps=$($cfg.fps),scale='min(1280,iw)':-2" "$fr\%04d.png"
    $frames = @(Get-ChildItem $fr -Filter *.png | Sort-Object Name)
    if (-not $frames) { throw 'ffmpeg не смог прочитать видео' }
    $n = 0
    foreach ($f in $frames) {
      $n++; $status.Text = "Кадр $n из $($frames.Count)"; [Windows.Forms.Application]::DoEvents()
      $bmp = New-Picture @($f.FullName) $false
      $bmp.Save((Join-Path $fo $f.Name), [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    }
    $status.Text = 'Собираю видео...'; [Windows.Forms.Application]::DoEvents()
    & $ff -v error -y -framerate $cfg.fps -i "$fo\%04d.png" -vf 'pad=ceil(iw/2)*2:ceil(ih/2)*2' -c:v libx264 -pix_fmt yuv420p -crf 20 $mp4
    if (-not (Test-Path $mp4)) { throw 'Не удалось собрать видео' }
  } finally {
    foreach ($x in $btns) { $x.Enabled = $true }
    foreach ($d in $fr, $fo) { if (Test-Path $d) { Remove-Item $d -Recurse -Force } }
  }
  $lively = @("$env:LOCALAPPDATA\Programs\Lively Wallpaper\livelycu.exe") + (Get-Command livelycu.exe -ErrorAction SilentlyContinue).Source |
            Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
  if ($lively) {
    & $lively setwp --file $mp4
    $status.Text = 'Готово, видео отправлено в Lively'
  } else {
    Start-Process explorer.exe "/select,`"$mp4`""
    $status.Text = 'Готово: добавь файл в Lively'
    [void][Windows.Forms.MessageBox]::Show("Видео готово: $mp4`nУстанови Lively Wallpaper (бесплатно) и перетащи файл в его окно.", 'ASCII-видео')
  }
}

function Set-LockScreen($file) {
  Add-Type -AssemblyName System.Runtime.WindowsRuntime
  [void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
  [void][Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]
  [void][Windows.Foundation.IAsyncAction, Windows.Foundation, ContentType = WindowsRuntime]
  $ext = [System.WindowsRuntimeSystemExtensions]
  $opTask = $ext.GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
  } | Select-Object -First 1
  $t = $opTask.MakeGenericMethod([Windows.Storage.StorageFile]).Invoke($null, @([Windows.Storage.StorageFile]::GetFileFromPathAsync($file)))
  [void]$t.Wait(-1)
  $actTask = $ext.GetMethod('AsTask', [Type[]]@([Windows.Foundation.IAsyncAction]))
  $t2 = $actTask.Invoke($null, @([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($t.Result)))
  [void]$t2.Wait(-1)
}

# --- background runs: slideshow and right-click menu ---
if ($mode -eq 'slide') { Set-Ascii @(Get-Photos $cfg.folder | Sort-Object { Get-Random }); exit }
if ($mode -eq 'set') { Set-Ascii @($argImg); exit }

# --- window ---
[Windows.Forms.Application]::EnableVisualStyles()
$form = New-Object Windows.Forms.Form
$form.Text = 'ASCII Wallpaper'; $form.ClientSize = '780,590'; $form.StartPosition = 'CenterScreen'
$state = @{ files = @() }
if ($env:IMG) { $state.files = @($env:IMG) }

function Add-Ctl($type, $text, $x, $y, $w) {
  $c = New-Object "Windows.Forms.$type"
  $c.Text = $text; $c.SetBounds($x, $y, $w, 24); $form.Controls.Add($c); $c
}
function Add-Combo($label, $y, $items, $index) {
  [void](Add-Ctl Label $label 10 $y 90)
  $c = Add-Ctl ComboBox '' 100 $y 150
  $c.DropDownStyle = 'DropDownList'; $c.Items.AddRange($items); $c.SelectedIndex = $index; $c
}
function Add-Number($label, $y, $min, $max, $val) {
  [void](Add-Ctl Label $label 10 $y 140)
  $c = Add-Ctl NumericUpDown '' 150 $y 100
  $c.Minimum = $min; $c.Maximum = $max; $c.Value = $c.Maximum; $c.Value = $val; $c
}
function Add-Check($label, $y, $val) { $c = Add-Ctl CheckBox $label 10 $y 240; $c.Checked = $val; $c }

$bPhoto = Add-Ctl Button 'Выбрать фото' 10 10 240
$cStyle = Add-Combo 'Стиль' 45 @('Цветной','Матрица','Янтарный','Чёрно-белый','Неон','Лёд','Огонь','Закат','Радуга','Сепия','Фиолетовый','Свой цвет') $cfg.style
$cChars = Add-Combo 'Символы' 75 @('Классика','Блоки','0 и 1','Брайль (точки)','Моё имя','Подробная','Точки','Катакана','HEX','Математика') $cfg.chars
[void](Add-Ctl Label 'Имя' 10 105 90)
$tName = Add-Ctl TextBox $cfg.name 100 105 150
$nSize = Add-Number 'Размер символа' 135 6 30 $cfg.size
$nBright = Add-Number 'Яркость' 165 -100 100 $cfg.bright
$nContr = Add-Number 'Контраст, %' 195 50 200 $cfg.contrast
$bBg = Add-Ctl Button 'Цвет фона' 10 225 118
$bFg = Add-Ctl Button 'Цвет символов' 132 225 118
$kAuto = Add-Check 'Автоконтраст' 255 $cfg.auto
$kEdges = Add-Check 'Контуры' 280 $cfg.edges
$kMulti = Add-Check 'Разные фото на мониторы' 305 $cfg.multi
$kMenu = Add-Check 'Пункт в меню правой кнопки' 330 $cfg.menu
$kSlide = Add-Check 'Слайдшоу из папки' 355 $cfg.slide
$bFolder = Add-Ctl Button 'Выбрать папку' 10 380 240
$nMin = Add-Number 'Менять раз в, мин' 410 1 1440 $cfg.minutes
$bPreview = Add-Ctl Button 'Превью' 10 450 240
$bSet = Add-Ctl Button 'Поставить на обои' 10 480 240
$bUndo = Add-Ctl Button 'Вернуть прежние обои' 10 510 240
$bLock = Add-Ctl Button 'Поставить на экран блокировки' 10 540 240
$view = Add-Ctl Panel '' 265 10 505
$view.Height = 480; $view.BackColor = 'Black'
[Windows.Forms.Panel].GetProperty('DoubleBuffered', [Reflection.BindingFlags]'Instance,NonPublic').SetValue($view, $true, $null)
$view.Add_Paint({
  param($sender, $e)
  $e.Graphics.Clear([Drawing.Color]::Black)
  $pic = $state.big
  if (-not $pic) { return }
  $w = $view.ClientSize.Width; $h = $view.ClientSize.Height
  $k = [Math]::Min($w / $pic.Width, $h / $pic.Height)
  $dw = [int]($pic.Width * $k); $dh = [int]($pic.Height * $k)
  $e.Graphics.InterpolationMode = 'HighQualityBilinear'
  $e.Graphics.DrawImage($pic, [int](($w - $dw) / 2), [int](($h - $dh) / 2), $dw, $dh)
})

[void](Add-Ctl Label 'Кадров/с' 265 535 70)
$nFps = Add-Ctl NumericUpDown '' 340 535 60
$nFps.Minimum = 1; $nFps.Maximum = 30; $nFps.Value = $cfg.fps
[void](Add-Ctl Label 'Секунд' 410 535 60)
$nSecs = Add-Ctl NumericUpDown '' 475 535 60
$nSecs.Minimum = 1; $nSecs.Maximum = 120; $nSecs.Value = $cfg.secs
$bVideo = Add-Ctl Button 'Видео в ASCII-обои' 265 495 240
$status = Add-Ctl Label '' 515 500 260
[void](Add-Ctl Label 'Размер фото' 265 565 85)
$cFit = Add-Ctl ComboBox '' 355 565 260
$cFit.DropDownStyle = 'DropDownList'
$cFit.Items.AddRange(@('Заполнить с обрезкой', 'Растянуть на весь экран', 'Вписать целиком (с полями)'))
$cFit.SelectedIndex = $cfg.fit

function Read-Window {
  $cfg.style = $cStyle.SelectedIndex; $cfg.chars = $cChars.SelectedIndex; $cfg.name = $tName.Text
  $cfg.size = [int]$nSize.Value; $cfg.bright = [int]$nBright.Value; $cfg.contrast = [int]$nContr.Value
  $cfg.auto = $kAuto.Checked; $cfg.edges = $kEdges.Checked; $cfg.multi = $kMulti.Checked
  $cfg.fit = $cFit.SelectedIndex; $cfg.fps = [int]$nFps.Value; $cfg.secs = [int]$nSecs.Value; $cfg.menu = $kMenu.Checked; $cfg.slide = $kSlide.Checked; $cfg.minutes = [int]$nMin.Value
  $cfg | ConvertTo-Json | Set-Content $cfgFile -Encoding UTF8
}
function Select-Photos {
  $d = New-Object Windows.Forms.OpenFileDialog
  $d.Filter = 'Фото|*.jpg;*.jpeg;*.png;*.bmp;*.gif'; $d.Multiselect = $true
  if ($d.ShowDialog() -eq 'OK') { $state.files = @($d.FileNames) }
}
function Invoke-Safe($action) {
  try { $form.Cursor = 'WaitCursor'; & $action }
  catch { [void][Windows.Forms.MessageBox]::Show("$_", 'Ошибка') }
  finally { $form.Cursor = 'Default' }
}

function Show-Preview { $view.Invalidate() }

$bPhoto.Add_Click({ Invoke-Safe { Select-Photos } })
$bBg.Add_Click({
  $d = New-Object Windows.Forms.ColorDialog
  if ($d.ShowDialog() -eq 'OK') { $cfg.bg = $d.Color.ToArgb() }
})
$bFg.Add_Click({
  $d = New-Object Windows.Forms.ColorDialog
  if ($d.ShowDialog() -eq 'OK') { $cfg.fg = $d.Color.ToArgb(); $cStyle.SelectedIndex = 11 }
})
$bFolder.Add_Click({
  $d = New-Object Windows.Forms.FolderBrowserDialog
  if ($d.ShowDialog() -eq 'OK') { $cfg.folder = $d.SelectedPath }
})
$bPreview.Add_Click({ Invoke-Safe {
  Read-Window
  if (-not $state.files) { Select-Photos }
  if ($state.files) {
    if ($state.big) { $state.big.Dispose() }
    $state.big = New-Picture $state.files $cfg.multi
    Show-Preview
  }
} })
$bSet.Add_Click({ Invoke-Safe {
  Read-Window
  if ($env:SELF) { Get-Content -LiteralPath $env:SELF -Raw -Encoding UTF8 | Set-Content $app -Encoding UTF8 }
  $run = "--headless powershell -NoProfile -STA -ExecutionPolicy Bypass -File `"$app`""
  if ($cfg.menu) {
    [void](New-Item "$menuKey\command" -Force)
    Set-ItemProperty $menuKey '(default)' 'Сделать ASCII-обоями'
    Set-ItemProperty "$menuKey\command" '(default)' "conhost.exe $run set `"%1`""
  } elseif (Test-Path $menuKey) { Remove-Item $menuKey -Recurse }
  if ($cfg.slide) {
    if (-not $cfg.folder -or -not (Get-Photos $cfg.folder)) { throw 'Выбери папку с фото' }
    $act = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument "$run slide"
    $trg = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes $cfg.minutes)
    [void](Register-ScheduledTask -TaskName 'AsciiWallpaper' -Action $act -Trigger $trg -Force)
    Set-Ascii @(Get-Photos $cfg.folder | Sort-Object { Get-Random })
  } else {
    Unregister-ScheduledTask -TaskName 'AsciiWallpaper' -Confirm:$false -ErrorAction SilentlyContinue
    if (-not $state.files) { Select-Photos }
    if ($state.files) { Set-Ascii $state.files }
  }
} })
$bUndo.Add_Click({ Invoke-Safe {
  if (-not (Test-Path $oldFile)) { throw 'Прежние обои ещё не сохранялись' }
  Unregister-ScheduledTask -TaskName 'AsciiWallpaper' -Confirm:$false -ErrorAction SilentlyContinue
  $kSlide.Checked = $false; Read-Window
  $old = Get-Content $oldFile -Raw -Encoding UTF8 | ConvertFrom-Json
  Apply-Wallpaper ([string]$old.path) $old.style $old.tile
} })

$bVideo.Add_Click({ Invoke-Safe {
  $d = New-Object Windows.Forms.OpenFileDialog
  $d.Filter = 'Видео|*.mp4;*.mkv;*.avi;*.mov;*.webm;*.gif'
  if ($d.ShowDialog() -eq 'OK') { Read-Window; Convert-Video $d.FileName }
} })

$bLock.Add_Click({ Invoke-Safe {
  Read-Window
  if (-not $state.files) { Select-Photos }
  if ($state.files) {
    $bmp = New-Picture $state.files $false
    $lf = Join-Path $dir ('lock_' + (Get-Date -Format 'yyyyMMddHHmmss') + '.png')
    $bmp.Save($lf, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    Set-LockScreen $lf
    Get-ChildItem $dir -Filter 'lock_*.png' | Where-Object { $_.FullName -ne $lf } | Remove-Item -ErrorAction SilentlyContinue
    $status.Text = 'Экран блокировки обновлён'
  }
} })

$g0 = $form.CreateGraphics(); $scale = $g0.DpiX / 96; $g0.Dispose()
function New-Panel($dock) {
  $x = New-Object Windows.Forms.Panel
  $x.Dock = $dock
  $x
}
$pl = New-Panel 'Left'; $pl.Width = 260
$plTop = New-Panel 'Fill'
$plBot = New-Panel 'Bottom'; $plBot.Height = 150
$pb = New-Panel 'Bottom'; $pb.Height = 100
$main = New-Panel 'Fill'; $main.Padding = '5,10,10,0'
foreach ($c in @($form.Controls)) {
  if ($c -eq $view) { continue }
  if ($c.Left -lt 260) {
    if ($c.Top -ge 450) { $c.Top -= 440; $c.Parent = $plBot } else { $c.Parent = $plTop }
  } else {
    $c.Left -= 260; $c.Top -= 490; $c.Parent = $pb
  }
}
$view.Dock = 'Fill'; $view.Parent = $main
$pb.Parent = $main
$plTop.Parent = $pl; $plBot.Parent = $pl
$form.Controls.Add($main); $form.Controls.Add($pl)
$view.BringToFront(); $plTop.BringToFront(); $main.BringToFront()
$view.Add_Resize({ $view.Invalidate() })
$form.Scale((New-Object Drawing.SizeF($scale, $scale)))
$form.MinimumSize = $form.Size
[void]$form.ShowDialog()