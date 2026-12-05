# Vẽ QR cho https://gfood.com.vn/bao-gia/ từ ma trận điểm (mức sửa lỗi H, 33x33) do qrcode-generator tạo.
param([string]$Color = "#08561a", [string]$Suffix = "", [string]$Logo = "logo-gfood.png")
Add-Type -AssemblyName System.Drawing
$hex = "1fcc5db7f,10436ba41,17474625d,17417e75d,175971b5d,104adca41,1fd55557f,001fb9500,067ac3ed0,0f8c04ac9,12c79438f,0da6a2079,0dc8b39aa,0537f6d0c,167b10868,171f9bede,0b55909de,0790c3ed7,1de8ba4f6,043ce0432,0d455f94c,1c10dd10d,07fb8277d,0eabb50a8,12f3145f3,00183fb10,1fda7fb54,104f9431f,174e177fe,175a3ad20,175c851cc,10437dbc9,1fc6a30b4".Split(",")
$n = 33; $margin = 4; $cell = 36; $px = $cell * ($n + 2 * $margin)
$dark = [System.Drawing.ColorTranslator]::FromHtml($Color)
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path

$m = foreach ($h in $hex) {
  $v = [Convert]::ToUInt64($h, 16)
  ,(0..($n - 1) | ForEach-Object { (($v -shr ($n - 1 - $_)) -band 1) -eq 1 })
}

function New-Qr([bool]$withLogo) {
  $bmp = New-Object System.Drawing.Bitmap $px, $px
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.Clear([System.Drawing.Color]::White)
  $b = New-Object System.Drawing.SolidBrush $dark
  for ($r = 0; $r -lt $n; $r++) { for ($c = 0; $c -lt $n; $c++) {
    if ($m[$r][$c]) { $g.FillRectangle($b, ($c + $margin) * $cell, ($r + $margin) * $cell, $cell, $cell) } } }
  if ($withLogo) {
    $logo = [System.Drawing.Image]::FromFile((Join-Path $dir "..\img\$Logo"))
    $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'AntiAlias'
    $bw = [int]($n * $cell * 0.30); $lh = $bw * $logo.Height / $logo.Width; $bh = [int]($lh + $cell * 1.6)
    $bx = [int](($px - $bw) / 2); $by = [int](($px - $bh) / 2); $pad = [int]($cell * 0.8); $rad = [int]($cell * 1.5)
    $rect = New-Object System.Drawing.Rectangle ($bx - $pad), ($by - $pad), ($bw + 2 * $pad), ($bh + 2 * $pad)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = 2 * $rad
    $path.AddArc($rect.X, $rect.Y, $d, $d, 180, 90); $path.AddArc($rect.Right - $d, $rect.Y, $d, $d, 270, 90)
    $path.AddArc($rect.Right - $d, $rect.Bottom - $d, $d, $d, 0, 90); $path.AddArc($rect.X, $rect.Bottom - $d, $d, $d, 90, 90); $path.CloseFigure()
    $g.FillPath([System.Drawing.Brushes]::White, $path)
    $g.DrawImage($logo, [single]$bx, [single]($by + ($bh - $lh) / 2), [single]$bw, [single]$lh)
    $logo.Dispose()
  }
  $g.Dispose(); return $bmp
}

$p1 = New-Qr $false; $p1.Save((Join-Path $dir "qr-gfood-bao-gia$Suffix.png"), [System.Drawing.Imaging.ImageFormat]::Png); $p1.Dispose()
$p2 = New-Qr $true;  $p2.Save((Join-Path $dir "qr-gfood-bao-gia$Suffix-logo.png"), [System.Drawing.Imaging.ImageFormat]::Png); $p2.Dispose()

# SVG (vector, in ấn không vỡ)
$size = $n + 2 * $margin
$sb = New-Object System.Text.StringBuilder
[void]$sb.Append("<svg xmlns=""http://www.w3.org/2000/svg"" viewBox=""0 0 $size $size"" shape-rendering=""crispEdges""><rect width=""$size"" height=""$size"" fill=""#fff""/><path fill=""$Color"" d=""")
for ($r = 0; $r -lt $n; $r++) { for ($c = 0; $c -lt $n; $c++) { if ($m[$r][$c]) { [void]$sb.Append("M$($c + $margin) $($r + $margin)h1v1h-1z") } } }
[void]$sb.Append("""/></svg>")
[IO.File]::WriteAllText((Join-Path $dir "qr-gfood-bao-gia$Suffix.svg"), $sb.ToString(), (New-Object Text.UTF8Encoding $false))
Get-ChildItem $dir -Filter "qr-gfood-*" | Select-Object Name, Length
