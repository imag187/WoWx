# Original WoWX controller glyphs, rendered as 64px transparent TGA textures.
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$base = $PSScriptRoot
$names = @('CP_L_UP','CP_L_DOWN','CP_L_LEFT','CP_L_RIGHT','CP_R_UP','CP_R_DOWN','CP_R_LEFT','CP_R_RIGHT','CP_TL1','CP_TR1','CP_TL2','CP_TR2','CP_T_L3','CP_T_R3','CP_X_LEFT','CP_X_RIGHT','CP_X_CENTER','CP_L_GRIP','CP_L_GRIP1','CP_L_GRIP2','CP_R_GRIP','CP_R_GRIP1','CP_R_GRIP2')
function Save-Tga($bmp,$file) {
 $w=$bmp.Width; $h=$bmp.Height; $bytes=[byte[]]::new(18+$w*$h*4)
 $bytes[2]=2; $bytes[12]=$w%256; $bytes[13]=[int]($w/256); $bytes[14]=$h%256; $bytes[15]=[int]($h/256); $bytes[16]=32; $bytes[17]=40
 $i=18
 for($y=0;$y -lt $h;$y++){for($x=0;$x -lt $w;$x++){ $c=$bmp.GetPixel($x,$y);$bytes[$i]=$c.B;$bytes[$i+1]=$c.G;$bytes[$i+2]=$c.R;$bytes[$i+3]=$c.A;$i+=4 }}
 [IO.File]::WriteAllBytes($file,$bytes)
}
foreach($style in @('PS5','XBOX','SWITCH')) {
 $dir=Join-Path $base $style; New-Item -ItemType Directory -Force $dir | Out-Null
 foreach($name in $names) {
  $bmp=[Drawing.Bitmap]::new(192,192,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g=[Drawing.Graphics]::FromImage($bmp);$g.SmoothingMode='AntiAlias';$g.TextRenderingHint='AntiAliasGridFit';$g.Clear([Drawing.Color]::Transparent)
  $fill=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(245,18,29,50));$edge=[Drawing.Pen]::new([Drawing.Color]::FromArgb(255,197,159,82),7)
  # The badge follows the rounded, subtly curved outline of the WoWX app icon.
  $shape=[Drawing.Drawing2D.GraphicsPath]::new()
  $shape.StartFigure();$shape.AddLine(28,17,63,17);$shape.AddBezier(63,17,77,8,115,8,129,17)
  $shape.AddLine(129,17,164,17);$shape.AddBezier(164,17,175,17,178,23,178,34)
  $shape.AddLine(178,34,178,63);$shape.AddBezier(178,63,187,79,187,113,178,129)
  $shape.AddLine(178,129,178,158);$shape.AddBezier(178,158,178,169,175,175,164,175)
  $shape.AddLine(164,175,129,175);$shape.AddBezier(129,175,115,184,77,184,63,175)
  $shape.AddLine(63,175,28,175);$shape.AddBezier(28,175,17,175,14,169,14,158)
  $shape.AddLine(14,158,14,129);$shape.AddBezier(14,129,5,113,5,79,14,63)
  $shape.AddLine(14,63,14,34);$shape.AddBezier(14,34,14,23,17,17,28,17);$shape.CloseFigure()
  $g.FillPath($fill,$shape);$g.DrawPath($edge,$shape);$shape.Dispose()
  $white=[Drawing.Color]::FromArgb(255,239,240,243);$color=$white;$label=''
  if($name -match '^CP_L_(UP|DOWN|LEFT|RIGHT)$') {
   $arrow=@{UP=@(96,43,55,118,137,118);DOWN=@(55,74,137,74,96,149);LEFT=@(43,96,118,55,118,137);RIGHT=@(74,55,149,96,74,137)}[$Matches[1]]
   $pts=[Drawing.PointF[]]@([Drawing.PointF]::new($arrow[0],$arrow[1]),[Drawing.PointF]::new($arrow[2],$arrow[3]),[Drawing.PointF]::new($arrow[4],$arrow[5]));$brush=[Drawing.SolidBrush]::new($white);$g.FillPolygon($brush,$pts);$brush.Dispose()
  } elseif($name -match '^CP_R_(UP|DOWN|LEFT|RIGHT)$') {
   $side=$Matches[1]
   if($style -eq 'PS5') {
    $color=@{UP=[Drawing.Color]::FromArgb(122,219,181);DOWN=[Drawing.Color]::FromArgb(126,180,255);LEFT=[Drawing.Color]::FromArgb(238,156,194);RIGHT=[Drawing.Color]::FromArgb(247,135,135)}[$side]
    $pen=[Drawing.Pen]::new($color,10);$pen.LineJoin='Round';$pen.StartCap='Round';$pen.EndCap='Round'
    switch($side){'UP' {$p=[Drawing.PointF[]]@([Drawing.PointF]::new(96,48),[Drawing.PointF]::new(142,132),[Drawing.PointF]::new(50,132));$g.DrawPolygon($pen,$p)} 'DOWN' {$g.DrawLine($pen,59,59,133,133);$g.DrawLine($pen,133,59,59,133)} 'LEFT' {$g.DrawRectangle($pen,58,58,76,76)} 'RIGHT' {$g.DrawEllipse($pen,55,55,82,82)}}
    $pen.Dispose()
   } else {
    if($style -eq 'XBOX') {$label=@{UP='Y';DOWN='A';LEFT='X';RIGHT='B'}[$side];$color=@{UP=[Drawing.Color]::FromArgb(245,209,81);DOWN=[Drawing.Color]::FromArgb(117,212,140);LEFT=[Drawing.Color]::FromArgb(120,174,249);RIGHT=[Drawing.Color]::FromArgb(245,133,133)}[$side]}
    else {$label=@{UP='X';DOWN='B';LEFT='Y';RIGHT='A'}[$side]}
   }
  } elseif (($style -eq 'PS5' -or $style -eq 'XBOX') -and ($name -eq 'CP_X_LEFT' -or $name -eq 'CP_X_RIGHT')) {
   $pen=[Drawing.Pen]::new($white,9);$pen.StartCap='Round';$pen.EndCap='Round';$pen.LineJoin='Round'
   if ($name -eq 'CP_X_RIGHT') {
    foreach ($y in @(62,96,130)) {$g.DrawLine($pen,56,$y,136,$y)}
   } elseif ($style -eq 'PS5') {
    $g.DrawLine($pen,64,96,125,59);$g.DrawLine($pen,64,96,125,133)
    $dot=[Drawing.SolidBrush]::new($white)
    foreach ($point in @(@(61,96),@(129,56),@(129,136))) {$g.FillEllipse($dot,($point[0]-10),($point[1]-10),20,20)}
    $dot.Dispose()
   } else {
    $g.DrawRectangle($pen,50,70,66,58);$g.DrawLine($pen,75,54,137,54);$g.DrawLine($pen,137,54,137,110)
   }
   $pen.Dispose()
  } else {
   $label=@{CP_TL1='L1';CP_TR1='R1';CP_TL2='L2';CP_TR2='R2';CP_T_L3='L3';CP_T_R3='R3';CP_X_LEFT='−';CP_X_RIGHT='+';CP_X_CENTER='●';CP_L_GRIP='L';CP_L_GRIP1='L1';CP_L_GRIP2='L2';CP_R_GRIP='R';CP_R_GRIP1='R1';CP_R_GRIP2='R2'}[$name]
   if($style -eq 'XBOX') {$label=@{CP_TL1='LB';CP_TR1='RB';CP_TL2='LT';CP_TR2='RT';CP_T_L3='LS';CP_T_R3='RS';CP_X_LEFT='−';CP_X_RIGHT='+';CP_X_CENTER='●';CP_L_GRIP='L';CP_L_GRIP1='LB';CP_L_GRIP2='LT';CP_R_GRIP='R';CP_R_GRIP1='RB';CP_R_GRIP2='RT'}[$name]}
   if($style -eq 'SWITCH') {$label=@{CP_TL1='L';CP_TR1='R';CP_TL2='ZL';CP_TR2='ZR';CP_T_L3='LS';CP_T_R3='RS';CP_X_LEFT='−';CP_X_RIGHT='+';CP_X_CENTER='●';CP_L_GRIP='L';CP_L_GRIP1='L';CP_L_GRIP2='ZL';CP_R_GRIP='R';CP_R_GRIP1='R';CP_R_GRIP2='ZR'}[$name]}
  }
  if($label){$font=[Drawing.Font]::new('Arial',$(if($label.Length -gt 1){60}else{67}),[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel);$brush=[Drawing.SolidBrush]::new($color);$fmt=[Drawing.StringFormat]::new();$fmt.Alignment='Center';$fmt.LineAlignment='Center';$g.DrawString($label,$font,$brush,[Drawing.RectangleF]::new(15,12,162,163),$fmt);$fmt.Dispose();$brush.Dispose();$font.Dispose()}
  $g.Dispose();$fill.Dispose();$edge.Dispose()
  $small=[Drawing.Bitmap]::new(64,64,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$sg=[Drawing.Graphics]::FromImage($small);$sg.InterpolationMode='HighQualityBicubic';$sg.Clear([Drawing.Color]::Transparent);$sg.DrawImage($bmp,0,0,64,64);$sg.Dispose();Save-Tga $small (Join-Path $dir ($name+'.tga'));$small.Dispose();$bmp.Dispose()
 }
}
