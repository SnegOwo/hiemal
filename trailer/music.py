# Cuts the music of the trailers bar by bar, so every scene starts on the beat.
# music.py <song.wav> <out.wav> <long|short|new>
# "stand" (prod. kuriously), 152 bpm. Free to use with credit, which the last
# shot gives: https://www.youtube.com/watch?v=Rp-n-04hMyQ
import sys
import numpy as np
from scipy.io import wavfile

FIRST, BAR = .049, 4 * 60 / 152
# Bars of the song, in the order the trailer plays them: (from, to).
# 4 is the drop, 39 a bar of near silence, 40 comes back in full, 62 rings out.
CUTS = {
    'long': [(0, 24), (34, 38), (38, 44), (62, 64)],
    'short': [(3, 8), (40, 42), (62, 63)],
    'new': [(2, 14), (38, 44), (62, 63)],
}
rate, song = wavfile.read(sys.argv[1])
song = song.astype(np.float64)
fade = int(.012 * rate)
out = np.zeros((0, song.shape[1]))
for a, b in CUTS[sys.argv[3]]:
    start = int((FIRST + a * BAR) * rate)
    piece = song[max(0, start - fade):int((FIRST + b * BAR) * rate)].copy()
    if start < fade:
        piece = np.vstack([np.zeros((fade - start, song.shape[1])), piece])
    if len(out):
        ramp = np.linspace(0, 1, fade)[:, None]
        piece[:fade] = piece[:fade] * ramp + out[-fade:] * (1 - ramp)
        out = np.vstack([out[:-fade], piece])
    else:
        out = piece[fade:]
end = int(.6 * rate)
out[-end:] *= np.linspace(1, 0, end)[:, None] ** 1.5
wavfile.write(sys.argv[2], rate, np.clip(out, -32767, 32767).astype(np.int16))
print(sys.argv[3], round(len(out) / rate, 3), 's', round(len(out) / rate / BAR, 2), 'bars')
