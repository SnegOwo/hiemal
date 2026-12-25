# Films the trailer with the app's own code: wide and tall, then a small gif.
# Needs ffmpeg, a folder of posters with a list.json ({"file": ...} each), and
# two screenshots of the app.
param([string]$Posters, [string]$Screens, [string]$Frames = "$env:TEMP\hiemal-trailer")
Set-Location (Split-Path $PSScriptRoot)
$env:FILM_POSTERS = $Posters; $env:FILM_SCREENS = $Screens
$env:FILM_FPS = '60'; $env:FILM_RATIO = '2'; $env:FILM_EVERY = '1'
foreach ($shape in @(@('0', 'hiemal-hanabi'), @('1', 'hiemal-hanabi-tall'))) {
  $env:FILM_TALL = $shape[0]; $env:FILM_OUT = "$Frames\$($shape[1])"
  New-Item -ItemType Directory -Force $env:FILM_OUT | Out-Null
  Remove-Item "$env:FILM_OUT\*.png"
  cmd /c "flutter test trailer/trailer_test.dart 2>&1" | Select-Object -Last 1
  cmd /c "ffmpeg -y -v error -framerate 60 -i `"$env:FILM_OUT\%05d.png`" -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -movflags +faststart trailer\$($shape[1]).mp4 2>&1"
}
cmd /c "ffmpeg -y -v error -i trailer\hiemal-hanabi.mp4 -vf `"fps=12,scale=640:-1:flags=area,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=none:diff_mode=rectangle`" -loop 0 trailer\hiemal-hanabi.gif 2>&1"
Get-ChildItem trailer\hiemal-hanabi* | ForEach-Object { "$($_.Name) $([math]::Round($_.Length / 1MB, 1)) MB" }
