#!/usr/bin/env python3
"""The loudness table for scripts/dev/sound_levels.gd: /usr/bin/python3 -W ignore tools/sound_levels.py <movie.avi> <log.txt>"""
import audioop, math, subprocess, sys
FF = "/opt/homebrew/opt/ffmpeg-full/bin/ffmpeg"
R = 48000
d = subprocess.run([FF, "-v", "error", "-i", sys.argv[1], "-vn", "-ac", "1", "-ar", str(R), "-af", "highpass=f=80", "-f", "s16le", "-"], stdout=subprocess.PIPE).stdout
db = lambda x: 20 * math.log10(max(x, 1) / 32768.0)
rows = []
for line in open(sys.argv[2], errors="ignore"):
    if not line.startswith("LEVEL "):
        continue
    _, i, key, dist, who = line.split()
    a = int((1.0 + int(i) * 2.2) * R) * 2
    c = d[a:a + int(2.15 * R) * 2]
    if len(c) < R:
        continue
    w = int(0.1 * R) * 2
    loud = max(audioop.rms(c[k:k + w], 2) for k in range(0, len(c) - w, w // 2 // 2 * 2))
    rows.append((who, key, float(dist), db(loud), db(audioop.max(c, 2))))
for who, key, dist, loud, pk in sorted(rows, key=lambda r: -r[3]):
    print("%-6s %-22s %4.0f m  loud %6.1f dB  peak %6.1f dB  %s" % (who, key, dist, loud, pk, "#" * max(0, int((loud + 60) / 1.5))))
