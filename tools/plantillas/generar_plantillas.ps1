# Genera las plantillas de diseño de salas (docs/plantillas/*.png), A4 a 200 ppp.
# Ejecutar desde la raíz del proyecto:
#   powershell -NoProfile -Command "& ([scriptblock]::Create((Get-Content -Raw -Encoding UTF8 tools/plantillas/generar_plantillas.ps1)))"
# Medidas tomadas del juego: sala 20 x 20 m, paredes de 10 m, sombra 0,8 x 1,5 m,
# salto de la sombra 2 m de alto (velocidad 10, gravedad 25, avance 4 m/s).

Add-Type -AssemblyName System.Drawing

$out = Join-Path (Get-Location) "docs/plantillas"
New-Item -ItemType Directory -Force $out | Out-Null

$ink    = [System.Drawing.Color]::FromArgb(30, 34, 40)
$soft   = [System.Drawing.Color]::FromArgb(205, 212, 220)
$mid    = [System.Drawing.Color]::FromArgb(140, 150, 162)
$accent = [System.Drawing.Color]::FromArgb(40, 90, 160)
$fontT  = New-Object System.Drawing.Font("Segoe UI", 44, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fontH  = New-Object System.Drawing.Font("Segoe UI", 28, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fontN  = New-Object System.Drawing.Font("Segoe UI", 24, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fontS  = New-Object System.Drawing.Font("Segoe UI", 19, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)

function New-Page($w, $h) {
	$bmp = New-Object System.Drawing.Bitmap($w, $h)
	$bmp.SetResolution(200, 200)
	$g = [System.Drawing.Graphics]::FromImage($bmp)
	$g.SmoothingMode = "AntiAlias"
	$g.TextRenderingHint = "AntiAliasGridFit"
	$g.Clear([System.Drawing.Color]::White)
	return @($bmp, $g)
}

function Text($g, $s, $font, $color, $x, $y, $align = "Near", $angle = 0) {
	$brush = New-Object System.Drawing.SolidBrush($color)
	$fmt = New-Object System.Drawing.StringFormat
	$fmt.Alignment = $align
	$fmt.LineAlignment = "Center"
	if ($angle -ne 0) {
		$state = $g.Save()
		$g.TranslateTransform($x, $y)
		$g.RotateTransform($angle)
		$g.DrawString($s, $font, $brush, 0, 0, $fmt)
		$g.Restore($state)
	} else {
		$g.DrawString($s, $font, $brush, [single]$x, [single]$y, $fmt)
	}
}

function Pen($color, $width) { return New-Object System.Drawing.Pen($color, [single]$width) }

# Cuadrícula de w x h metros a s px por metro; línea gruesa cada 5 m.
function Grid($g, $x0, $y0, $wm, $hm, $s) {
	$thin = Pen $soft 1.5
	$thick = Pen $mid 2.5
	for ($i = 0; $i -le $wm; $i++) {
		$p = if ($i % 5 -eq 0) { $thick } else { $thin }
		$g.DrawLine($p, $x0 + $i * $s, $y0, $x0 + $i * $s, $y0 + $hm * $s)
	}
	for ($j = 0; $j -le $hm; $j++) {
		$p = if ($j % 5 -eq 0) { $thick } else { $thin }
		$g.DrawLine($p, $x0, $y0 + $j * $s, $x0 + $wm * $s, $y0 + $j * $s)
	}
	$g.DrawRectangle((Pen $ink 5), $x0, $y0, $wm * $s, $hm * $s)
}

function Field($g, $label, $x, $y, $len) {
	Text $g $label $fontN $ink $x $y
	$lw = $g.MeasureString($label, $fontN).Width
	$g.DrawLine((Pen $mid 2), $x + $lw + 8, $y + 14, $len, $y + 14)  # $len = x final de la línea
}

function Box($g, $x, $y, $w, $h, $fill) {
	$g.FillRectangle((New-Object System.Drawing.SolidBrush($fill)), [single]$x, [single]$y, [single]$w, [single]$h)
	$g.DrawRectangle((Pen $ink 2.5), [single]$x, [single]$y, [single]$w, [single]$h)
}

# ---------------------------------------------------------------- 1. Planta
$page = New-Page 1654 2339; $bmp = $page[0]; $g = $page[1]
$s = 68; $x0 = 147; $y0 = 300
Text $g "SOMBRA · Planta de la sala (vista desde arriba)" $fontT $ink 827 70 "Center"
Field $g "Sala:" 147 150 930
Field $g "Instalación / nivel:" 980 150 1507
Text $g "1 cuadro = 1 m. La sala mide 20 x 20 m. Líneas gruesas cada 5 m." $fontS $mid 827 205 "Center"

Text $g "FONDO  (pared del fondo)" $fontH $ink 827 ($y0 - 52) "Center"
Text $g "DELANTE" $fontH $ink 827 ($y0 + 20 * $s + 62) "Center"
Text $g "PARED IZQUIERDA" $fontH $ink ($x0 - 78) ($y0 + 10 * $s) "Center" -90
Text $g "PARED DERECHA" $fontH $ink ($x0 + 20 * $s + 78) ($y0 + 10 * $s) "Center" 90
Grid $g $x0 $y0 20 20 $s
for ($i = 0; $i -le 20; $i += 5) {
	Text $g ("x " + ($i - 10)) $fontS $mid ($x0 + $i * $s) ($y0 - 18) "Center"
	Text $g ("z " + ($i - 10)) $fontS $mid ($x0 - 30) ($y0 + $i * $s) "Center"
}
# Cámara
$cx = $x0 + 10 * $s; $cy = $y0 + 20 * $s + 115
$cam = [System.Drawing.PointF[]]@(
	(New-Object System.Drawing.PointF($cx, ($cy - 28))),
	(New-Object System.Drawing.PointF(($cx - 22), ($cy + 10))),
	(New-Object System.Drawing.PointF(($cx + 22), ($cy + 10))))
$g.FillPolygon((New-Object System.Drawing.SolidBrush($accent)), $cam)
Text $g "cámara (mira hacia el fondo)" $fontS $accent ($cx + 36) ($cy - 6)

# Piezas a escala
$ly = $y0 + 20 * $s + 175
Text $g "Piezas a escala (recórtalas o cálcalas)" $fontH $ink $x0 $ly
$py = $ly + 45
$px = $x0
Box $g $px $py (1.8 * $s) (1.8 * $s) ([System.Drawing.Color]::FromArgb(222, 205, 170))
Text $g "Caja (pequeña o alta)" $fontS $ink ($px + 0.9 * $s) ($py + 1.8 * $s + 22) "Center"
Text $g "1,8 x 1,8 m" $fontS $mid ($px + 0.9 * $s) ($py + 1.8 * $s + 46) "Center"
$px += 3.3 * $s
Box $g $px $py (1.2 * $s) (1.1 * $s) ([System.Drawing.Color]::FromArgb(190, 190, 190))
Text $g "Torre de palanca" $fontS $ink ($px + 0.6 * $s) ($py + 1.8 * $s + 22) "Center"
Text $g "1,2 x 1,1 m" $fontS $mid ($px + 0.6 * $s) ($py + 1.8 * $s + 46) "Center"
$px += 2.9 * $s
$g.FillEllipse((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(245, 190, 90))), [single]$px, [single]$py, [single]$s, [single]$s)
$g.DrawEllipse((Pen $ink 2.5), [single]$px, [single]$py, [single]$s, [single]$s)
Text $g "Linterna" $fontS $ink ($px + 0.5 * $s) ($py + 1.8 * $s + 22) "Center"
Text $g "1 cuadro" $fontS $mid ($px + 0.5 * $s) ($py + 1.8 * $s + 46) "Center"
$px += 2.6 * $s
$g.DrawLine((Pen $accent 8), [single]$px, [single]($py + 0.5 * $s), [single]($px + 3 * $s), [single]($py + 0.5 * $s))
Text $g "Puerta lateral" $fontS $ink ($px + 1.5 * $s) ($py + 1.8 * $s + 22) "Center"
Text $g "unos 3 m" $fontS $mid ($px + 1.5 * $s) ($py + 1.8 * $s + 46) "Center"
$px += 4.2 * $s
$g.DrawLine((Pen $accent 8), [single]$px, [single]($py + 0.5 * $s), [single]($px + 4 * $s), [single]($py + 0.5 * $s))
Text $g "Puerta del fondo" $fontS $ink ($px + 2 * $s) ($py + 1.8 * $s + 22) "Center"
Text $g "4 m" $fontS $mid ($px + 2 * $s) ($py + 1.8 * $s + 46) "Center"

$ky = $py + 1.8 * $s + 105
Text $g "Símbolos" $fontH $ink $x0 $ky
$keys = @(
	"Letra (a, b, c…) = cada objeto; su función va en la hoja de objetos",
	"Flecha de una caja = de dónde sale y adónde debe llegar",
	"Zona rayada = abismo o hueco en el suelo     ~~~ = humo (marca su ancho y largo)",
	"E = entrada del cuerpo     S = salida     Flecha desde la linterna = hacia qué pared ilumina"
)
for ($k = 0; $k -lt $keys.Count; $k++) { Text $g ("•  " + $keys[$k]) $fontS $ink $x0 ($ky + 42 + $k * 32) }

$bmp.Save((Join-Path $out "1_planta.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()

# ---------------------------------------------------------------- 2-4. Paredes
$walls = @(
	@{ file = "2_pared_izquierda.png"; name = "PARED IZQUIERDA"; left = "delante"; right = "fondo (esquina con la pared del fondo)" },
	@{ file = "3_pared_fondo.png";     name = "PARED DEL FONDO"; left = "esquina con la pared izquierda"; right = "esquina con la pared derecha" },
	@{ file = "4_pared_derecha.png";   name = "PARED DERECHA";   left = "fondo (esquina con la pared del fondo)"; right = "delante" }
)
foreach ($wall in $walls) {
	$page = New-Page 2339 1654; $bmp = $page[0]; $g = $page[1]
	$s = 88; $x0 = 130; $y0 = 215
	Text $g ("SOMBRA · " + $wall.name + " (vista desde dentro de la sala)") $fontT $ink 1170 55 "Center"
	Field $g "Sala:" 130 125 1010
	Field $g "Iluminada por la linterna:" 1100 125 2209
	Text $g "1 cuadro = 1 m. 20 m de ancho x 10 m de alto. Sombrea en gris la zona iluminada y dibuja las siluetas negras como quieres que queden." $fontS $mid 1170 170 "Center"
	Grid $g $x0 $y0 20 10 $s
	$g.DrawLine((Pen $ink 8), $x0, $y0 + 10 * $s, $x0 + 20 * $s, $y0 + 10 * $s)
	for ($j = 0; $j -le 10; $j += 2) { Text $g ("" + $j + " m") $fontS $mid ($x0 - 14) ($y0 + (10 - $j) * $s) "Far" }
	for ($i = 0; $i -le 20; $i += 5) { Text $g ("" + $i) $fontS $mid ($x0 + $i * $s) ($y0 + 10 * $s + 22) "Center" }
	Text $g ("← " + $wall.left) $fontN $accent $x0 ($y0 + 10 * $s + 58)
	Text $g ($wall.right + " →") $fontN $accent ($x0 + 20 * $s) ($y0 + 10 * $s + 58) "Far"
	Text $g "suelo" $fontS $ink ($x0 + 20 * $s + 14) ($y0 + 10 * $s)

	# Referencias a la misma escala
	$by = 1600  # línea de suelo de las referencias
	$rx = $x0
	Text $g "A la misma escala:" $fontH $ink $rx ($by - 330)
	$shadowBrush = New-Object System.Drawing.SolidBrush($ink)
	# Sombra y su salto
	$g.FillRectangle($shadowBrush, [single]$rx, [single]($by - 1.5 * $s), [single](0.8 * $s), [single](1.5 * $s))
	$arc = New-Object System.Collections.Generic.List[System.Drawing.PointF]
	for ($t = 0.0; $t -le 0.8001; $t += 0.04) {
		$ax = $rx + 0.4 * $s + 4.0 * $t * $s
		$ay = $by - 0.75 * $s - (10.0 * $t - 12.5 * $t * $t) * $s
		$arc.Add((New-Object System.Drawing.PointF([single]$ax, [single]$ay)))
	}
	$dash = Pen $accent 3; $dash.DashStyle = "Dash"
	$g.DrawLines($dash, $arc.ToArray())
	$g.DrawLine((Pen $accent 2), [single]($rx + 2.4 * $s), [single]($by - 0.75 * $s), [single]($rx + 2.4 * $s), [single]($by - 2.75 * $s))
	Text $g "2 m" $fontS $accent ($rx + 2.5 * $s) ($by - 1.75 * $s)
	Text $g "Sombra 0,8 x 1,5 m · salta 2 m de alto y ~3 m de largo" $fontS $ink $rx ($by + 25)
	$rx += 6.0 * $s
	$crate = [System.Drawing.Color]::FromArgb(70, 70, 76)
	Box $g $rx ($by - 1.4 * $s) (1.8 * $s) (1.4 * $s) $crate
	Text $g "Caja pequeña 1,4 m" $fontS $ink ($rx + 0.9 * $s) ($by + 25) "Center"
	$rx += 3.0 * $s
	Box $g $rx ($by - 3.2 * $s) (1.8 * $s) (3.2 * $s) $crate
	Text $g "Caja alta 3,2 m" $fontS $ink ($rx + 0.9 * $s) ($by + 25) "Center"
	$rx += 2.9 * $s
	Box $g $rx ($by - 3.0 * $s) (1.2 * $s) (3.0 * $s) $crate
	$g.DrawLine((Pen $ink 7), [single]($rx + 0.6 * $s), [single]($by - 3.0 * $s), [single]($rx + 0.95 * $s), [single]($by - 3.6 * $s))
	Text $g "Torre con palanca ~3,9 m" $fontS $ink ($rx + 0.6 * $s) ($by + 25) "Center"
	$nx = $rx + 2.6 * $s
	$notes = @(
		"La silueta crece cuanto más lejos de la pared",
		"está el objeto (y más cerca de la linterna).",
		"Dibuja el tamaño que quieres en la pared:",
		"yo coloco la linterna y los objetos para que",
		"caigan así, o te aviso si no se puede.",
		"Pinchos: dibújalos donde la sombra no debe pisar."
	)
	for ($k = 0; $k -lt $notes.Count; $k++) { Text $g $notes[$k] $fontS $ink $nx ($by - 300 + $k * 34) }

	$bmp.Save((Join-Path $out $wall.file), [System.Drawing.Imaging.ImageFormat]::Png)
	$g.Dispose(); $bmp.Dispose()
}

# ---------------------------------------------------------------- 5. Objetos y solución
$page = New-Page 1654 2339; $bmp = $page[0]; $g = $page[1]
Text $g "SOMBRA · Objetos y solución" $fontT $ink 827 70 "Center"
Field $g "Sala:" 110 150 1544
$cols = @(@("Letra", 110), @("Qué es", 230), @("¿Se mueve?", 640), @("Cómo empieza", 860), @("Qué activa / qué hace", 1150), @("", 1544))
$ty = 220; $rowH = 62; $rows = 12
$g.FillRectangle((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(232, 236, 242))), 110, $ty, 1434, $rowH)
for ($c = 0; $c -lt $cols.Count - 1; $c++) { Text $g $cols[$c][0] $fontN $ink ($cols[$c][1] + 12) ($ty + $rowH / 2) }
for ($r = 0; $r -le $rows + 1; $r++) { $g.DrawLine((Pen $mid 2), 110, $ty + $r * $rowH, 1544, $ty + $r * $rowH) }
foreach ($c in $cols) { $g.DrawLine((Pen $mid 2), $c[1], $ty, $c[1], $ty + ($rows + 1) * $rowH) }
$hy = $ty + ($rows + 1) * $rowH + 30
Text $g "Ejemplos — ¿Se mueve?: fija / empujable / gira.  Cómo empieza: encendida, apagada, abierta, cerrada, cíclico." $fontS $mid 110 $hy

$sy = $hy + 70
Text $g "Solución paso a paso (en el orden en que la imaginas: quién se mueve, cuerpo o sombra, y qué hace)" $fontH $ink 110 $sy
for ($n = 1; $n -le 12; $n++) {
	$ly = $sy + 30 + $n * 62
	Text $g ("" + $n + ".") $fontN $ink 110 $ly
	$g.DrawLine((Pen $mid 2), 160, $ly + 18, 1544, $ly + 18)
}
$ny = $sy + 30 + 13 * 62 + 20
Text $g "Notas (ambiente, luz, lo que el jugador debe ver al entrar…)" $fontH $ink 110 $ny
for ($n = 1; $n -le 4; $n++) { $g.DrawLine((Pen $mid 2), 110, $ny + 18 + $n * 62, 1544, $ny + 18 + $n * 62) }

$bmp.Save((Join-Path $out "5_objetos_y_solucion.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
Write-Output "Plantillas en $out"
