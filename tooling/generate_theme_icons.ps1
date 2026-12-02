Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\vipma\source\repos\LunoraRealms'
$outDir = Join-Path $root 'assets\icons\themes'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$themes = @(
  @{id='botanical'; bg='#F0F1E8'; accent='#71845E'; ink='#303A2B'; detail='#B4975A'; motif='leaf'},
  @{id='lavender'; bg='#F0ECF5'; accent='#9580AE'; ink='#393044'; detail='#C8B8D9'; motif='spark'},
  @{id='midnight'; bg='#171B30'; accent='#9B91C7'; ink='#F0ECF5'; detail='#B8A8D8'; motif='star'},
  @{id='moonlight'; bg='#202943'; accent='#B5B9DA'; ink='#F4F1F8'; detail='#8C95C6'; motif='moon'},
  @{id='rose_garden'; bg='#F5ECEB'; accent='#B77D84'; ink='#49343A'; detail='#D5A5A9'; motif='rose'},
  @{id='vintage_library'; bg='#EAE0CC'; accent='#92734B'; ink='#382D22'; detail='#B4975A'; motif='quill'}
)
function C($hex) { [System.Drawing.ColorTranslator]::FromHtml($hex) }
function Make-Png([int]$size, $theme) {
  $bmp = New-Object System.Drawing.Bitmap($size,$size,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.Clear([System.Drawing.Color]::Transparent)
  $g.ScaleTransform($size / 256.0,$size / 256.0)
  $bg=C $theme.bg; $ac=C $theme.accent; $ink=C $theme.ink; $detail=C $theme.detail
  $path=New-Object System.Drawing.Drawing2D.GraphicsPath
  $path.AddArc(20,20,216,216,180,90); $path.AddArc(20,20,216,216,270,90); $path.AddArc(20,20,216,216,0,90); $path.AddArc(20,20,216,216,90,90); $path.CloseFigure()
  $g.FillPath((New-Object System.Drawing.SolidBrush($bg)),$path)
  $g.DrawPath((New-Object System.Drawing.Pen($ac,5)),$path)
  $g.DrawEllipse((New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(110,$ac),2)),34,34,188,188)
  $p=New-Object System.Drawing.Pen($ink,9); $p.StartCap='Round'; $p.EndCap='Round'
  $g.DrawArc($p,72,48,112,132,180,180); $g.DrawLine($p,72,114,72,157); $g.DrawLine($p,184,114,184,157)
  $g.FillEllipse((New-Object System.Drawing.SolidBrush($detail)),145,48,34,34)
  $g.FillEllipse((New-Object System.Drawing.SolidBrush($bg)),157,42,32,32)
  $g.FillPolygon((New-Object System.Drawing.SolidBrush($ink)),@(
    (New-Object System.Drawing.PointF(91,70)),(New-Object System.Drawing.PointF(96,83)),(New-Object System.Drawing.PointF(109,88)),(New-Object System.Drawing.PointF(96,93)),(New-Object System.Drawing.PointF(91,106)),(New-Object System.Drawing.PointF(86,93)),(New-Object System.Drawing.PointF(73,88)),(New-Object System.Drawing.PointF(86,83))
  ))
  $book=New-Object System.Drawing.Pen($ac,8); $book.StartCap='Round'; $book.EndCap='Round'; $book.LineJoin='Round'
  $g.DrawBezier($book,49,153,72,142,99,148,128,165); $g.DrawBezier($book,128,165,157,148,184,142,207,153)
  $g.DrawLine($book,128,164,128,197); $g.DrawBezier($book,49,153,49,178,61,195,91,202); $g.DrawBezier($book,207,153,207,178,195,195,165,202)
  $g.DrawLine((New-Object System.Drawing.Pen($detail,3)),70,174,103,179); $g.DrawLine((New-Object System.Drawing.Pen($detail,3)),153,179,186,174)
  switch ($theme.motif) {
    'leaf' { $g.DrawBezier((New-Object System.Drawing.Pen($ac,5)),119,30,95,13,91,42,119,49); $g.DrawBezier((New-Object System.Drawing.Pen($ac,5)),119,30,143,13,147,42,119,49) }
    'spark' { $g.DrawLine((New-Object System.Drawing.Pen($detail,4)),128,20,128,43); $g.DrawLine((New-Object System.Drawing.Pen($detail,4)),116,31,140,31); $g.DrawLine((New-Object System.Drawing.Pen($detail,3)),119,22,137,40); $g.DrawLine((New-Object System.Drawing.Pen($detail,3)),137,22,119,40) }
    'star' { $g.FillEllipse((New-Object System.Drawing.SolidBrush($detail)),116,21,24,24); $g.FillEllipse((New-Object System.Drawing.SolidBrush($bg)),123,17,24,24) }
    'moon' { $g.FillEllipse((New-Object System.Drawing.SolidBrush($detail)),113,18,30,30); $g.FillEllipse((New-Object System.Drawing.SolidBrush($bg)),125,13,28,28) }
    'rose' { $g.DrawEllipse((New-Object System.Drawing.Pen($ac,4)),116,18,24,24); $g.DrawEllipse((New-Object System.Drawing.Pen($detail,3)),121,23,14,14); $g.DrawLine((New-Object System.Drawing.Pen($ac,3)),128,38,128,49) }
    'quill' { $g.DrawBezier((New-Object System.Drawing.Pen($ac,5)),111,45,103,26,129,12,145,18); $g.DrawLine((New-Object System.Drawing.Pen($detail,3)),112,44,143,16) }
  }
  $ms=New-Object System.IO.MemoryStream; $bmp.Save($ms,[System.Drawing.Imaging.ImageFormat]::Png); $bytes=$ms.ToArray()
  $ms.Dispose(); $g.Dispose(); $bmp.Dispose(); $path.Dispose()
  return ,$bytes
}
foreach($theme in $themes) {
  $sizes=@(256,64,48,32,16); $images=@()
  foreach($sz in $sizes) { $images += ,(Make-Png $sz $theme) }
  $stream=New-Object System.IO.MemoryStream; $writer=New-Object System.IO.BinaryWriter($stream)
  $writer.Write([UInt16]0); $writer.Write([UInt16]1); $writer.Write([UInt16]$sizes.Count); $offset=6+16*$sizes.Count
  for($i=0;$i -lt $sizes.Count;$i++) {
    $sz=$sizes[$i]; $bytes=$images[$i]; $w=if($sz -eq 256){[byte]0}else{[byte]$sz}
    $writer.Write($w); $writer.Write($w); $writer.Write([byte]0); $writer.Write([byte]0); $writer.Write([UInt16]1); $writer.Write([UInt16]32)
    $writer.Write([UInt32]$bytes.Length); $writer.Write([UInt32]$offset); $offset += $bytes.Length
  }
  foreach($bytes in $images) { $writer.Write($bytes) }; $writer.Flush()
  [System.IO.File]::WriteAllBytes((Join-Path $outDir ($theme.id+'.ico')),$stream.ToArray())
  $writer.Dispose(); $stream.Dispose(); Write-Output ('Created '+$theme.id+'.ico')
}
Copy-Item (Join-Path $outDir 'moonlight.ico') (Join-Path $root 'windows\runner\resources\app_icon.ico') -Force
