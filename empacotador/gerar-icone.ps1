# Desenha os dois ícones. app\instalador.ico, do PanglossSetup.exe: laranja com uma engrenagem, para não ser confundido com o programa.
# app\icone.ico, do programa: um quadrado arredondado com duas estrelas, o sinal que muitos programas usam para inteligência artificial.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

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
function Add-Engrenagem($Desenho, $Pincel, [double]$Meio, [double]$Raio, [int]$Dentes, [double]$Furo) {
    $c = New-Object Drawing.Drawing2D.GraphicsPath   # o círculo do furo, dentro do contorno, fica vazado
    $passo = 2 * [math]::PI / $Dentes; $dentro = $Raio * 0.74
    $pontos = @(for ($i = 0; $i -lt $Dentes; $i++) {
        foreach ($q in @(-0.31, $dentro), @(-0.19, $Raio), @(0.19, $Raio), @(0.31, $dentro)) {
            $a = ($i + $q[0]) * $passo
            New-Object Drawing.PointF ([float]($Meio + $q[1] * [math]::Sin($a))), ([float]($Meio - $q[1] * [math]::Cos($a)))
        }
    })
    $c.AddPolygon([Drawing.PointF[]]$pontos)
    $f = $Raio * $Furo
    $c.AddEllipse([float]($Meio - $f), [float]($Meio - $f), [float](2 * $f), [float](2 * $f))
    $Desenho.FillPath($Pincel, $c); $c.Dispose()
}
function New-Figura([int]$T, [bool]$Instalador) {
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
    $cores = if ($Instalador) { [Drawing.Color]::FromArgb(245, 158, 11), [Drawing.Color]::FromArgb(214, 69, 20) } else { [Drawing.Color]::FromArgb(124, 58, 237), [Drawing.Color]::FromArgb(14, 116, 214) }
    $fundo = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.PointF 0, 0), (New-Object Drawing.PointF $T, $T), $cores[0], $cores[1]
    $g.FillPath($fundo, $c)
    if ($Instalador) {
        if ($T -le 24) { Add-Engrenagem $g ([Drawing.Brushes]::White) ($T * 0.5) ($T * 0.42) 6 0.36 }   # pequeno: menos dentes e sem a estrela
        else {
            Add-Engrenagem $g ([Drawing.Brushes]::White) ($T * 0.5) ($T * 0.40) 8 0.50
            Add-Estrela $g ([Drawing.Brushes]::White) ($T * 0.5) ($T * 0.5) ($T * 0.165)
        }
    }
    elseif ($T -le 20) { Add-Estrela $g ([Drawing.Brushes]::White) ($T * 0.5) ($T * 0.5) ($T * 0.42) }   # pequeno demais para duas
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
foreach ($nome in 'icone.ico', 'instalador.ico') {
$destino = Join-Path (Split-Path $PSScriptRoot) "app\$nome"
$partes = @($tamanhos | ForEach-Object { $i = New-Figura $_ ($nome -eq 'instalador.ico'); , (Get-Bytes $i); $i.Dispose() })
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
}
