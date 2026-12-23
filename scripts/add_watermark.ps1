<#
.SYNOPSIS
  在照片上叠加「今日水印相机」风格的确定性水印（车牌 / 时间日期 / 星期天气 / 地点 / 海拔 / 右下角标识）。
  原图不拉伸、不变形；未提供的字段自动省略对应区块，不编造信息。

.PARAMETER InputImage
  输入图片：本地路径或 http(s) 图片链接。

.PARAMETER OutputImage
  输出 PNG 路径。

.PARAMETER Plate
  车牌，如 京ECX732；留空则不显示车牌标签。

.PARAMETER Time
  时间，如 00:47；留空则不显示大时间。

.PARAMETER Date
  日期，如 2026-12-05；留空则时间行不显示日期与分隔竖条。

.PARAMETER Weekday
  星期，如 星期六；可与 Weather 合并为一行。

.PARAMETER Weather
  天气与温度，如 轻度雾霾 15℃。

.PARAMETER Location
  地点，如 徐州市铜山区・徐州市工大三森科技有限公司。

.PARAMETER Altitude
  海拔数值，如 36.8米；脚本自动加「海拔: 」前缀；留空则不显示海拔面板。

.PARAMETER NoBrand
  加上此开关则不绘制右下角「今日水印 · 相机真实可验」标识。

.EXAMPLE
  pwsh add_watermark.ps1 -InputImage photo.jpg -OutputImage out.png `
    -Plate 京ECX732 -Time 00:47 -Date 2026-12-05 -Weekday 星期六 `
    -Weather "轻度雾霾 15℃" -Location "徐州市铜山区・徐州市工大三森科技有限公司" -Altitude 36.8米
#>
param(
    [Parameter(Mandatory = $true)][string]$InputImage,
    [Parameter(Mandatory = $true)][string]$OutputImage,
    [string]$Plate = "",
    [string]$Time = "",
    [string]$Date = "",
    [string]$Weekday = "",
    [string]$Weather = "",
    [string]$Location = "",
    [string]$Altitude = "",
    [switch]$NoBrand
)

Add-Type -AssemblyName System.Drawing

# 远程图片先下载到临时文件（用户目录长路径，避免 TEMP 8.3 短名兼容问题）
$localInput = $InputImage
if ($InputImage -match '^https?://') {
    $localInput = Join-Path $env:USERPROFILE (".wm_tmp_" + [Guid]::NewGuid().ToString("N") + ".png")
    Invoke-WebRequest -Uri $InputImage -OutFile $localInput
}

$src = [System.Drawing.Image]::FromFile((Resolve-Path $localInput))
$W = $src.Width
$H = $src.Height
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.DrawImage($src, 0, 0, $W, $H)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

# 尺寸自适应：以 1225px 宽的基准稿为参照
$s = [Math]::Max(0.7, [Math]::Min(1.6, $W / 1225.0))

# 配色（取自样张）
$white = [System.Drawing.Color]::White
$shadow = [System.Drawing.Color]::FromArgb(140, 0, 0, 0)
$tagBlue = [System.Drawing.Color]::FromArgb(220, 90, 90, 172)
$altPanel = [System.Drawing.Color]::FromArgb(140, 45, 45, 45)
$scrimColor = [System.Drawing.Color]::FromArgb(170, 30, 30, 30)
$barOrange = [System.Drawing.Color]::FromArgb(240, 180, 41)
$brandTag = [System.Drawing.Color]::FromArgb(150, 225, 225, 225)

function New-Font([double]$size, [bool]$bold) {
    $style = if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
    New-Object System.Drawing.Font("Microsoft YaHei", $size, $style, [System.Drawing.GraphicsUnit]::Pixel)
}

function Measure-Text([System.Drawing.Graphics]$gr, [string]$text, [System.Drawing.Font]$font) {
    $sf = New-Object System.Drawing.StringFormat
    $gr.MeasureString($text, $font, [System.Drawing.PointF]::new(0, 0), $sf)
}

function Rounded-Rect([System.Drawing.Graphics]$gr, [System.Drawing.Brush]$brush, [float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    if ($w -le 0 -or $h -le 0) { return }
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    $gr.FillPath($brush, $path)
    $path.Dispose()
}

$bWhite = New-Object System.Drawing.SolidBrush($white)
$bShadow = New-Object System.Drawing.SolidBrush($shadow)
$sfCenter = New-Object System.Drawing.StringFormat
$sfCenter.Alignment = [System.Drawing.StringAlignment]::Center
$sfCenter.LineAlignment = [System.Drawing.StringAlignment]::Center

# 字号（基准稿 × 缩放）
$fPlate = New-Font (32 * $s) $true
$fTime = New-Font (68 * $s) $true
$fDate = New-Font (36 * $s) $true
$fWeather = New-Font (27 * $s) $false
$fLoc = New-Font (25 * $s) $false
$fAlt = New-Font (25 * $s) $true
$fBrand1 = New-Font (31 * $s) $true
$fBrand2 = New-Font (19 * $s) $false

# 组装天气/星期行
$weatherParts = @()
if ($Weekday.Trim()) { $weatherParts += $Weekday.Trim() }
if ($Weather.Trim()) { $weatherParts += $Weather.Trim() }
$weatherText = ($weatherParts -join "  ")

# 自上而下描述各行（渲染时自下而上堆叠）
$rows = New-Object System.Collections.ArrayList
function New-Row([hashtable]$base) {
    $row = [pscustomobject]($base + @{ W = 0.0; H = 0.0; Top = 0.0; Bottom = 0.0 })
    [void]$rows.Add($row)
}
if ($Plate.Trim()) {
    New-Row @{ Type = "tag"; Text = $Plate.Trim(); Font = $fPlate }
}
if ($Time.Trim() -or $Date.Trim()) {
    New-Row @{ Type = "time"; Time = $Time.Trim(); Date = $Date.Trim(); FontT = $fTime; FontD = $fDate }
}
if ($weatherText) {
    New-Row @{ Type = "text"; Text = $weatherText; Font = $fWeather }
}
if ($Location.Trim()) {
    New-Row @{ Type = "text"; Text = $Location.Trim(); Font = $fLoc }
}
if ($Altitude.Trim()) {
    New-Row @{ Type = "alt"; Text = "海拔: $($Altitude.Trim())"; Font = $fAlt }
}

if ($rows.Count -eq 0 -and $NoBrand) {
    throw "没有可绘制的水印内容：请至少提供一个字段，或去掉 -NoBrand。"
}

# 预测量各行高度与最大宽度
$left = 36 * $s
$bottomPad = 30 * $s
$gapLine = 8 * $s
$gapBlock = 10 * $s
$padX = 16 * $s
$maxW = 0.0
foreach ($row in $rows) {
    switch ($row.Type) {
        "tag" {
            $m = Measure-Text $g $row.Text $row.Font
            $row.W = $m.Width + 36 * $s
            $row.H = 56 * $s
            $maxW = [Math]::Max($maxW, $row.W)
        }
        "time" {
            $mT = if ($row.Time) { Measure-Text $g $row.Time $row.FontT } else { [System.Drawing.SizeF]::Empty }
            $mD = if ($row.Date) { Measure-Text $g $row.Date $row.FontD } else { [System.Drawing.SizeF]::Empty }
            $row.W = $mT.Width + $(if ($row.Date) { 18 * $s + 6 * $s + 20 * $s + $mD.Width } else { 0 })
            $row.H = [Math]::Max($mT.Height, $mD.Height)
            $maxW = [Math]::Max($maxW, $row.W)
        }
        "alt" {
            $m = Measure-Text $g $row.Text $row.Font
            $row.W = $m.Width + 32 * $s
            $row.H = 54 * $s
            $maxW = [Math]::Max($maxW, $row.W)
        }
        default {
            $m = Measure-Text $g $row.Text $row.Font
            $row.W = $m.Width + 20 * $s
            $row.H = $m.Height
            $maxW = [Math]::Max($maxW, $row.W)
        }
    }
}

# 自下而上计算各行 Y
$cursor = $H - $bottomPad
for ($i = $rows.Count - 1; $i -ge 0; $i--) {
    $row = $rows[$i]
    $row.Bottom = $cursor
    $row.Top = $cursor - $row.H
    $cursor = $row.Top - $(if ($row.Type -eq "tag") { $gapBlock } else { $gapLine })
}

# 左侧深色衬底（保证白字在浅色纸箱/地面上可读）
if ($rows.Count -gt 0) {
    $scrimTop = ($rows | Measure-Object -Property Top -Minimum).Minimum
    $scrimBottom = ($rows | Measure-Object -Property Bottom -Maximum).Maximum
    $brushScrim = New-Object System.Drawing.SolidBrush($scrimColor)
    Rounded-Rect $g $brushScrim ($left - $padX) ($scrimTop - $padX) ($maxW + 2 * $padX) (($scrimBottom - $scrimTop) + 2 * $padX) (14 * $s)
}

# 自上而下渲染各行
foreach ($row in $rows) {
    switch ($row.Type) {
        "tag" {
            $brushBlue = New-Object System.Drawing.SolidBrush($tagBlue)
            Rounded-Rect $g $brushBlue $left $row.Top $row.W $row.H (10 * $s)
            $rect = [System.Drawing.RectangleF]::new($left, $row.Top, $row.W, $row.H)
            $g.DrawString($row.Text, $row.Font, $bWhite, $rect, $sfCenter)
        }
        "time" {
            if ($row.Time) {
                $g.DrawString($row.Time, $row.FontT, $bShadow, [float]($left + 2 * $s), [float]($row.Top + 2 * $s))
                $g.DrawString($row.Time, $row.FontT, $bWhite, [float]$left, [float]$row.Top)
                $mT = Measure-Text $g $row.Time $row.FontT
                $barX = $left + $mT.Width + 18 * $s
            }
            if ($row.Date) {
                $brushOrange = New-Object System.Drawing.SolidBrush($barOrange)
                if ($row.Time) {
                    $g.FillRectangle($brushOrange, [float]$barX, [float]($row.Top + 6 * $s), 6 * $s, 64 * $s)
                    $dateX = $barX + 20 * $s
                } else {
                    $dateX = $left
                }
                $dateY = $row.Top + ($row.H - (Measure-Text $g $row.Date $row.FontD).Height) / 2
                $g.DrawString($row.Date, $row.FontD, $bShadow, [float]($dateX + 2 * $s), [float]($dateY + 2 * $s))
                $g.DrawString($row.Date, $row.FontD, $bWhite, [float]$dateX, [float]$dateY)
            }
        }
        "alt" {
            $brushAlt = New-Object System.Drawing.SolidBrush($altPanel)
            Rounded-Rect $g $brushAlt $left $row.Top $row.W $row.H (10 * $s)
            $rect = [System.Drawing.RectangleF]::new($left, $row.Top, $row.W, $row.H)
            $g.DrawString($row.Text, $row.Font, $bWhite, $rect, $sfCenter)
        }
        default {
            $g.DrawString($row.Text, $row.Font, $bShadow, [float]($left + 2 * $s), [float]($row.Top + 2 * $s))
            $g.DrawString($row.Text, $row.Font, $bWhite, [float]$left, [float]$row.Top)
        }
    }
}

# 右下角品牌标识
if (-not $NoBrand) {
    $right = $W - 36 * $s
    $brand1 = "今日水印"
    $msB1 = Measure-Text $g $brand1 $fBrand1
    $brand2a = "相机"
    $brand2b = "真实可验"
    $msB2a = Measure-Text $g $brand2a $fBrand2
    $msB2b = Measure-Text $g $brand2b $fBrand2
    # 两行整体抬到底部安全距离以内，避免被底边裁切
    $brandH = $msB1.Height + 6 * $s + ($msB2b.Height + 8 * $s)
    $b1Y = $H - $bottomPad - $brandH
    $g.DrawString($brand1, $fBrand1, $bShadow, [float]($right - $msB1.Width + 2 * $s), [float]($b1Y + 2 * $s))
    $g.DrawString($brand1, $fBrand1, $bWhite, [float]($right - $msB1.Width), [float]$b1Y)

    $b2Y = $b1Y + $msB1.Height + 6 * $s
    $tagPad = 6 * $s
    $b2bW = $msB2b.Width + $tagPad * 2
    $b2bX = $right - $b2bW
    $b2aX = $b2bX - $msB2a.Width - 4 * $s
    $brushBrandTag = New-Object System.Drawing.SolidBrush($brandTag)
    Rounded-Rect $g $brushBrandTag $b2bX ($b2Y + 4 * $s) $b2bW ($msB2b.Height + 8 * $s) (4 * $s)
    $g.DrawString($brand2a, $fBrand2, $bShadow, [float]($b2aX + 2 * $s), [float]($b2Y + 2 * $s))
    $g.DrawString($brand2a, $fBrand2, $bWhite, [float]$b2aX, [float]$b2Y)
    $rectB2b = [System.Drawing.RectangleF]::new($b2bX, ($b2Y + 4 * $s), $b2bW, ($msB2b.Height + 8 * $s))
    $g.DrawString($brand2b, $fBrand2, $bWhite, $rectB2b, $sfCenter)
}

$outDir = Split-Path $OutputImage -Parent
if ($outDir -and -not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
$bmp.Save($OutputImage, [System.Drawing.Imaging.ImageFormat]::Png)

$g.Dispose(); $bmp.Dispose(); $src.Dispose()
if ($localInput -ne $InputImage -and (Test-Path -LiteralPath $localInput)) {
    try { Remove-Item -LiteralPath $localInput -Force -ErrorAction Stop } catch { }
}
Write-Output "saved: $OutputImage ($W x $H)"
