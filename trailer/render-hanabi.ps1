# Films the trailers with the app's own code, wide and tall, and a small gif of
# the short one. Cuts: long (for people who never heard of hiemal), short, new.
# Needs ffmpeg, a folder of posters with a list.json ({"file": ...} each), and
# the song as a wav (see music.py), and screenshots in this order: home, detail, list, calendar, widgets.
param(
  [string]$Posters, [string]$Screens, [string]$Song, [string[]]$Cuts = @('short', 'long', 'new'),
  [string]$Frames = "$env:TEMP\hiemal-trailer")
Set-Location (Split-Path $PSScriptRoot)
$env:FILM_POSTERS = $Posters; $env:FILM_SCREENS = $Screens
$env:FILM_FPS = '60'; $env:FILM_RATIO = '2'; $env:FILM_EVERY = '1'
foreach ($cut in $Cuts) {
  python trailer\music.py $Song "$Frames\$cut.wav" $cut
  foreach ($shape in '', '-tall') {
    $name = "hiemal-$cut$shape"
    $env:FILM_CUT = $cut; $env:FILM_TALL = [int]($shape -ne ''); $env:FILM_OUT = "$Frames\$name"
    New-Item -ItemType Directory -Force $env:FILM_OUT | Out-Null
    Remove-Item "$env:FILM_OUT\*.png"
    cmd /c "flutter test trailer/trailer_test.dart 2>&1" | Select-Object -Last 1
    cmd /c "ffmpeg -y -v error -framerate 60 -i `"$env:FILM_OUT\%05d.png`" -i `"$Frames\$cut.wav`" -c:v libx264 -preset slower -crf 25 -tune animation -pix_fmt yuv420p -c:a aac -b:a 224k -shortest -movflags +faststart trailer\$name.mp4 2>&1"
    Remove-Item "$env:FILM_OUT" -Recurse
  }
}
cmd /c "ffmpeg -y -v error -i trailer\hiemal-short.mp4 -vf `"fps=14,scale=560:-1:flags=area,split[a][b];[a]palettegen=max_colors=72[p];[b][p]paletteuse=dither=none:diff_mode=rectangle`" -loop 0 trailer\hiemal-short.gif 2>&1"
Get-ChildItem trailer\hiemal-* | ForEach-Object { "$($_.Name) $([math]::Round($_.Length / 1MB, 1)) MB" }
