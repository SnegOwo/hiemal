# Requires Python with Playwright Chromium, and ffmpeg on PATH.
$ErrorActionPreference = 'Stop'
python "$PSScriptRoot\render.py"
if ($LASTEXITCODE) { throw 'Trailer render failed' }
