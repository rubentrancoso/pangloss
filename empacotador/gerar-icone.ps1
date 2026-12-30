# Desenha app\icone.ico: um quadrado arredondado com duas estrelas, o sinal que muitos programas usam para inteligência artificial.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$destino = Join-Path (Split-Path $PSScriptRoot) 'app\icone.ico'

function Add-Estrela($Desenho, $Pincel, [double]$X, [double]$Y, [double]$Raio) {
    # Quatro pontas com os lados curvados para dentro.
    $c = New-Object Drawing.Drawing2D.GraphicsPath
    $f = $Raio * 0.16
    $pontas = @(0, -1), @(1, 0), @(0, 1), @(-1, 0)
    for ($i = 0; $i -lt 4; $i++) {
        $a, $b = $pontas[$i], $pontas[($i + 1) % 4]
        $c.AddBezier([float]($X + $a[0] * $Raio), [float]($Y + $a[1] * $Raio), [float]($X + $a[0] * $f), [float]($Y + $a[1] * $f),
            [float]($X + $b[0] * $f), [float]($Y + $b[1] * $f), [float]($X + $b[0] * $Raio), [float]($Y + $b[1] * $Raio))
    }
    $c.CloseFigure(); $Desenho.FillPath($Pincel, $c); $c.Dispose()
}
function New-Figura([int]$T) {
    $img = New-Object Drawing.Bitmap $T, $T, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($img)
    $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'
    $m = $T * 0.03; $l = $T - 2 * $m; $d = $l * 0.44
    $c = New-Object Drawing.Drawing2D.GraphicsPath
    $c.AddArc([float]$m, [float]$m, [float]$d, [float]$d, 180, 90)
    $c.AddArc([float]($m + $l - $d), [float]$m, [float]$d, [float]$d, 270, 90)
    $c.AddArc([float]($m + $l - $d), [float]($m + $l - $d), [float]$d, [float]$d, 0, 90)
    $c.AddArc([float]$m, [float]($m + $l - $d), [float]$d, [float]$d, 90, 90)
    $c.CloseFigure()
    $fundo = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.PointF 0, 0), (New-Object Drawing.PointF $T, $T), ([Drawing.Color]::FromArgb(124, 58, 237)), ([Drawing.Color]::FromArgb(14, 116, 214))
    $g.FillPath($fundo, $c)
    if ($T -le 20) { Add-Estrela $g ([Drawing.Brushes]::White) ($T * 0.5) ($T * 0.5) ($T * 0.42) }   # pequeno demais para duas
    else {
        Add-Estrela $g ([Drawing.Brushes]::White) ($T * 0.44) ($T * 0.55) ($T * 0.33)
        Add-Estrela $g ([Drawing.Brushes]::White) ($T * 0.755) ($T * 0.265) ($T * 0.145)
    }
    $g.Dispose(); $img
}
function Get-Bytes($Img) {
    $m = New-Object IO.MemoryStream
    if ($Img.Width -ge 256) { $Img.Save($m, [Drawing.Imaging.ImageFormat]::Png); return , $m.ToArray() }
    # Tamanhos menores no formato antigo, que todas as partes do Windows leem.
    $w = New-Object IO.BinaryWriter $m
    $t = $Img.Width
    $w.Write([int]40); $w.Write([int]$t); $w.Write([int](2 * $t)); $w.Write([int16]1); $w.Write([int16]32)
    1..6 | ForEach-Object { $w.Write([int]0) }
    for ($y = $t - 1; $y -ge 0; $y--) { for ($x = 0; $x -lt $t; $x++) { $w.Write([int]$Img.GetPixel($x, $y).ToArgb()) } }
    $w.Write((New-Object byte[] ([int]([math]::Ceiling($t / 32) * 4 * $t))))
    , $m.ToArray()
}
$tamanhos = 16, 20, 24, 32, 40, 48, 64, 128, 256
$partes = @($tamanhos | ForEach-Object { $i = New-Figura $_; , (Get-Bytes $i); $i.Dispose() })
$s = New-Object IO.MemoryStream; $w = New-Object IO.BinaryWriter $s
$w.Write([int16]0); $w.Write([int16]1); $w.Write([int16]$tamanhos.Count)
$onde = 6 + 16 * $tamanhos.Count
for ($i = 0; $i -lt $tamanhos.Count; $i++) {
    $t = [byte]($tamanhos[$i] % 256)
    $w.Write($t); $w.Write($t); $w.Write([byte]0); $w.Write([byte]0); $w.Write([int16]1); $w.Write([int16]32)
    $w.Write([int]$partes[$i].Length); $w.Write([int]$onde); $onde += $partes[$i].Length
}
foreach ($p in $partes) { $w.Write([byte[]]$p) }
[IO.File]::WriteAllBytes($destino, $s.ToArray())
Get-Item -LiteralPath $destino | Select-Object FullName, Length | Format-List
