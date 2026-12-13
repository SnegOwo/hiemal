from base64 import b64decode
from pathlib import Path
import subprocess
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parent
frames = root / 'frames'
frames.mkdir(exist_ok=True)
fps = 24

with sync_playwright() as pw:
    browser = pw.chromium.launch(args=['--allow-file-access-from-files'])
    page = browser.new_page(viewport={'width': 1920, 'height': 1080})
    page.goto((root / 'index.html').as_uri() + '?t=0')
    page.evaluate('window.ready')

    def frame(t):
        data = page.evaluate('t => {setTime(t); return canvas.toDataURL().split(",")[1]}', t)
        return b64decode(data)

    assert frame(-1) == frame(0) == frame('invalid')
    black = frame(22)
    for t in (1, 4, 7, 11, 15, 20):
        still = frame(t)
        assert still != black
        (frames / f'still-{t}.png').write_bytes(still)
    assert frame(7) == (frames / 'still-7.png').read_bytes()
    with subprocess.Popen([
        'ffmpeg', '-loglevel', 'error', '-y', '-f', 'image2pipe', '-framerate', str(fps),
        '-c:v', 'png', '-i', '-', '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
        '-movflags', '+faststart', str(root / 'hiemal-trailer.mp4')
    ], stdin=subprocess.PIPE) as encoder:
        for n in range(22 * fps):
            encoder.stdin.write(frame(n / fps))
    if encoder.returncode:
        raise SystemExit(encoder.returncode)
    browser.close()
