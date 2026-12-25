#!/usr/bin/env python3
"""Cuts the downloaded recordings (sound_originals/, on this Mac only) into the short sounds the game uses (sounds/).

Run with the Mac's own Python (it needs `audioop`, which newer Pythons dropped):
    /usr/bin/python3 -W ignore tools/make_sounds.py            everything
    /usr/bin/python3 -W ignore tools/make_sounds.py guns/      only names that start with this

Single sounds become mono 16-bit WAV (Godot plays mono in 3D), loops and long ones OGG. Every cut starts right on the
sound, fades out, and is set to the same peak, so loudness is decided in the game (autoload/sfx.gd), not here.
Who recorded what: sounds/CREDITS.md. Where each cut was taken: sounds/cuts.txt, written by this script.
"""
import audioop
import glob
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "sound_originals")
OUT = os.path.join(ROOT, "sounds")
FF = "/opt/homebrew/opt/ffmpeg-full/bin/ffmpeg"
R = 44100
G = "guns_library/unpacked/Prepared SFX Library/*/"
M = "military/DOD_"

# name, source, how to find the cuts, seconds, how many, extra ffmpeg filter
#   "shot"    separate bangs with quiet before them, loudest first
#   "step"    footsteps, cut before the next one starts
#   "whole"   the file as it is (a * in the source = one sound per file)
#   "loop"    the steadiest stretch, joined end to start without a click (OGG)
#   "long"    the loudest stretch (OGG)
#   [t, ...]  exactly these times
CUTS = [
    # guns: near = yours, far = somebody else's, from the same shot recorded farther away
    ("guns/rifle_near", G + "D_32P.wav", "shot", 1.6, 2, ""),
    ("guns/rifle_far", G + "D_24P.wav", "shot", 2.0, 2, ""),
    ("guns/ak_near", G + "C_28P.wav", "shot", 1.6, 4, ""),
    ("guns/ak_far", G + "C_31P.wav", "shot", 2.0, 2, ""),
    ("guns/mg_near", G + "M_21P.wav", "shot", 1.4, 4, ""),
    ("guns/mg_far", G + "M_26P.wav", "shot", 2.0, 3, ""),
    ("guns/sniper_near", G + "W_29P.wav", "shot", 2.4, 2, ""),
    ("guns/sniper_far", G + "W_24P.wav", "shot", 2.8, 2, ""),
    ("guns/smg_near", G + "G_31P.wav", "shot", 1.2, 3, ""),
    ("guns/smg_far", G + "G_20P.wav", "shot", 1.6, 2, ""),
    ("guns/pistol_near", G + "X_39P.wav", "shot", 1.4, 3, ""),
    ("guns/pistol_far", G + "X_31P.wav", "shot", 1.8, 2, ""),
    ("guns/shotgun_near", G + "O_21P.wav", "shot", 1.6, 2, ""),
    ("guns/shotgun_far", G + "O_17P.wav", "shot", 2.0, 2, ""),
    ("reload/rifle", "reload_rifle/assaultriflereload1.wav", "whole", 1.6, 1, ""),
    ("reload/rifle_b", "reload_rifle/gunreload1.wav", "whole", 1.6, 1, ""),
    ("reload/pump", "reload_rifle/shotguncock.wav", "whole", 0.6, 1, ""),
    ("reload/pistol", "reload_handgun/reload.wav", "whole", 1.6, 1, ""),
    ("reload/shotgun", "reload_shotgun/unpacked/*/*.mp3", "whole", 1.6, 6, ""),
    # big weapons (US military films: bangs and engines only, never voices)
    # soldiers shout right after most howitzer shots (they show as curved stripes in a spectrogram): only the clean ones,
    # cut short before the voice starts. The film from Norway (107715151) and the one from Texas (112000040) aren't used.
    ("big/howitzer", M + "109052950*.mp4", [25.42], 3.0, 1, ""),
    ("big/howitzer_short", M + "109052950*.mp4", [15.91, 35.83, 101.88], 1.15, 3, ""),
    ("big/tank_gun", M + "109635780*.mp4", [3.3, 7.6, 12.01, 33.13], 2.5, 4, ""),
    ("big/rocket", M + "109982401*.mp4", "shot", 4.0, 5, ""),
    ("big/rocket_close", M + "110059595*.mp4", "shot", 4.0, 5, ""),
    # explosions and things breaking
    ("boom/blast", "bsb_explosions/*.flac", "whole", 0.8, 3, ""),
    ("boom/bang", "bangs_fireworks/unpacked/bang_*.ogg", "whole", 1.4, 10, ""),
    ("boom/cannon", "bangs_fireworks/unpacked/cannon_*.ogg", "whole", 1.8, 5, ""),
    ("boom/distant", "commons_explosions/Explosions-LS100152.ogg", "shot", 1.4, 2, ""),
    ("break/glass", "breaking/unpacked/bfh1_glass_breaking_*.ogg", "whole", 1.6, 6, ""),
    ("break/glass_big", "bsb_glass/0148.wav", "whole", 1.8, 1, ""),
    ("break/rock", "breaking/unpacked/bfh1_rock_falling_*.ogg", "whole", 1.6, 9, ""),
    ("break/wood", "breaking/unpacked/bfh1_wood_breaking_*.ogg", "whole", 1.4, 4, ""),
    ("break/metal", "breaking/unpacked/bfh1_metal_falling_*.ogg", "whole", 1.6, 5, ""),
    ("hit/metal", "metal_wood/unpacked/metal_hit_*.ogg", "whole", 0.8, 5, ""),
    ("hit/wood", "metal_wood/unpacked/wood_hit_*.ogg", "whole", 0.7, 9, ""),
    ("hit/stone", "breaking/unpacked/bfh1_rock_breaking_*.ogg", "whole", 1.0, 3, ""),
    ("door/wood_slam", "metal_wood/unpacked/wood_slam_*.ogg", "whole", 1.0, 4, ""),
    ("door/metal_open", "metal_wood/unpacked/metal_open_01.ogg", "whole", 1.5, 1, ""),
    # footsteps
    ("step/concrete", "bsb_steps/1319.flac", "step", 0.38, 8, ""),
    ("step/stone", "bsb_steps/0514.flac", "step", 0.38, 6, "highpass=f=110,highpass=f=110"),
    ("step/wood", "bsb_steps/0165.wav", "step", 0.42, 8, ""),
    ("step/stairs", "bsb_steps/3215.flac", "step", 0.45, 6, ""),
    ("step/gravel", "bsb_steps/1117.flac", "step", 0.45, 8, ""),
    ("step/mud", "bsb_steps/0495.wav", "step", 0.45, 6, ""),
    ("step/grass", "bsb_steps/1843.flac", "step", 0.40, 6, ""),
    ("step/snow", "bsb_steps/3363.flac", "step", 0.40, 8, ""),
    # loops and weather
    ("loop/helicopter", "bsb_helicopters/2739.flac", "loop", 8.0, 1, ""),
    ("loop/helicopter_far", "bsb_helicopters/0861.wav", "loop", 8.0, 1, ""),
    ("loop/drone", "bsb_drones/3548.flac", "loop", 5.0, 1, ""),
    ("loop/radio_noise", "radio_noise/radio_noise_loop.wav", "loop", 6.0, 1, ""),
    ("loop/wind", "storm_wind/storm_arwen_2022.flac", "loop", 20.0, 1, ""),
    ("loop/rain", "nps_rain/nri-RainDEPO.mp3", "loop", 4.0, 1, ""),
    ("weather/thunder", "nps_thunder/nri-Thunder.mp3", "long", 9.0, 1, ""),
    ("weather/siren", "storm_siren/storm_3_siren.ogg", "long", 14.0, 1, ""),
]


def load(path, flt=""):
    cmd = [FF, "-nostdin", "-v", "error", "-threads", "1", "-i", path, "-vn"]
    if flt:
        cmd += ["-af", flt]
    p = subprocess.run(cmd + ["-ac", "1", "-ar", str(R), "-f", "s16le", "-"], stdout=subprocess.PIPE, check=True)
    return p.stdout


def part(d, t, secs):
    a = max(0, int(t * R)) * 2
    return d[a:a + int(secs * R) * 2]


def onsets(d):
    """Times where a sound starts: much louder than just before it."""
    w = R // 100
    e = [audioop.max(d[i * 2:(i + w) * 2], 2) for i in range(0, len(d) // 2 - w, w)]
    if not e:
        return []
    pk = max(e)
    on, last = [], -99
    for i in range(1, len(e)):
        before = max(e[max(0, i - 4):max(1, i - 1)] or [1])
        if e[i] > 0.22 * pk and e[i] > 2.0 * before and i - last > 12:
            on.append(i / 100.0)
            last = i
    return on


def shots(d, secs, n):
    """The n loudest bangs with nothing loud just before them, and no other bang right after."""
    on = onsets(d)
    found = []
    for k, t in enumerate(on):
        after = audioop.rms(part(d, t, 0.5) or b"\0\0", 2)
        before = audioop.rms(part(d, t - 0.35, 0.3) or b"\0\0", 2) if t > 0.4 else 0
        follow = [u for u in on if t + 0.12 < u < t + min(secs, 1.2)]
        if len(part(d, t, 0.5)) < R * 0.5 or before > 0.45 * after:
            continue
        found.append((after * (0.5 if follow else 1.0), t))
    found.sort(reverse=True)
    picked = []
    for _, t in found:
        if all(abs(t - u) > min(secs, 1.0) for u in picked):
            picked.append(t)
        if len(picked) == n:
            break
    return sorted(picked)


def steps(d, secs, n):
    """The clearest footsteps: each is a bump in loudness with quiet on both sides (soft steps have no sharp start)."""
    w = R // 100
    e = [audioop.rms(d[i * 2:(i + 3 * w) * 2], 2) for i in range(0, len(d) // 2 - 3 * w, w)]
    e = [sum(e[max(0, i - 2):i + 3]) / len(e[max(0, i - 2):i + 3]) for i in range(len(e))]
    before, after = 10, max(12, int(secs * 100) - 10)
    found = []
    for i in range(before + 2, len(e) - after - 2):
        near = e[i - before:i + after]
        if e[i] < max(near):
            continue
        edge = max(e[i - before], e[i + after - 1]) + 1.0
        found.append((e[i] ** 0.5 * min(12.0, e[i] / edge), (i - before) / 100.0))
    found.sort(reverse=True)
    picked = []
    for _, t in found:
        if all(abs(t - u) > secs for u in picked):
            picked.append(t)
        if len(picked) == n:
            break
    return sorted(picked)


def stretch(d, secs, steady):
    """Where the steadiest (loops) or loudest (long) stretch of `secs` starts."""
    k = max(1, int(secs))
    e = [audioop.rms(part(d, i, 1.0), 2) for i in range(len(d) // 2 // R)]
    best, at = None, 0
    for i in range(0, max(1, len(e) - k - (1 if steady else 0))):
        w = e[i:i + k]
        mean = sum(w) / len(w)
        score = (max(w) - min(w)) / (mean + 1.0) - 0.00004 * mean if steady else -mean
        if best is None or score < best:
            best, at = score, i
    return at


def finish(c, peak=0.89, fade=0.35, start=0.002):
    """Same peak for every sound, a click-free start and a fade at the end."""
    m = audioop.max(c, 2) or 1
    c = audioop.mul(c, 2, peak * 32767.0 / m)
    n = len(c) // 2
    out = []
    step = 64
    fa, fs = int(n * fade), max(1, int(start * R))
    for i in range(0, n, step):
        g = 1.0
        if i < fs:
            g = i / fs
        if i > n - fa:
            g = min(g, ((n - i) / fa) ** 1.5)
        out.append(audioop.mul(c[i * 2:(i + step) * 2], 2, g))
    return b"".join(out)


def looped(d, at, secs):
    """The end is blended into the start, so the loop has no seam."""
    x = 0.8
    body, tail = part(d, at, secs), part(d, at + secs, x)
    n = min(len(tail) // 2, int(x * R))
    if n < R // 10:                     # the recording is too short to blend: use what there is
        return audioop.mul(body, 2, 0.7 * 32767.0 / (audioop.max(body, 2) or 1))
    out, step = [], 32
    for i in range(0, n, step):
        g = i / n
        a = audioop.mul(body[i * 2:(i + step) * 2], 2, g ** 0.5)
        b = audioop.mul(tail[i * 2:(i + step) * 2], 2, (1.0 - g) ** 0.5)
        m = min(len(a), len(b))
        out.append(audioop.add(a[:m], b[:m], 2))
    c = b"".join(out) + body[sum(len(o) for o in out):]
    return audioop.mul(c, 2, 0.7 * 32767.0 / (audioop.max(c, 2) or 1))


def write(name, c, ogg):
    path = os.path.join(OUT, name + (".ogg" if ogg else ".wav"))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    enc = ["-c:a", "libvorbis", "-q:a", "5"] if ogg else ["-c:a", "pcm_s16le"]
    # shots and blasts are one sharp spike and then almost nothing: squeeze the spike so the body of the sound is heard
    if name.startswith(("guns/", "boom/", "break/")):
        enc = ["-af", "acompressor=threshold=0.05:ratio=5:attack=0.4:release=70:makeup=5,alimiter=limit=0.89:attack=0.5:release=30:level=0"] + enc
    subprocess.run([FF, "-nostdin", "-v", "error", "-y", "-f", "s16le", "-ar", str(R), "-ac", "1", "-i", "-"] + enc +
                   ["-map_metadata", "-1", path], input=c, check=True)
    return path


def main():
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    log, total, bad = [], 0, 0
    for name, src, how, secs, count, flt in CUTS:
        if not name.startswith(only):
            continue
        files = sorted(glob.glob(os.path.join(SRC, src)))
        made = []
        if not files:
            print("MISSING", name, src)
            bad += 1
            continue
        if how == "whole":
            for f in files[:count]:
                d = load(f, flt)
                on = onsets(d)
                t = max(0.0, on[0] - 0.02) if on and on[0] < 0.5 else 0.0
                made.append((f, t, finish(part(d, t, secs), fade=0.25)))
        else:
            d = load(files[0], flt)
            if how in ("loop", "long"):
                t = stretch(d, secs, how == "loop")
                c = looped(d, t, secs) if how == "loop" else finish(part(d, t, secs), fade=0.2, start=0.3)
                made.append((files[0], t, c))
            else:
                times = how if isinstance(how, list) else (steps if how == "step" else shots)(d, secs, count)
                lead = 0.0 if how == "step" else 0.004
                made = [(files[0], t, finish(part(d, max(0, t - lead), secs), fade=0.5)) for t in times]
        if len(made) < count:
            print("FEWER  %s: %d of %d" % (name, len(made), count))
        for i, (f, t, c) in enumerate(made):
            n = name if count == 1 else "%s_%d" % (name, i + 1)
            path = write(n, c, how in ("loop", "long"))
            total += os.path.getsize(path)
            log.append("%-26s %-60s at %.2f s, %.2f s long" % (n, os.path.basename(f)[:60], t, len(c) / 2 / R))
    path = os.path.join(OUT, "cuts.txt")
    old = {}
    if only and os.path.exists(path):
        old = {l.split()[0]: l for l in open(path).read().splitlines() if "/" in l.split(" ")[0]}
        old = {k: l for k, l in old.items() if not k.startswith(only)}
    old.update({l.split()[0]: l for l in log})
    with open(path, "w") as fh:
        fh.write("Where every sound was cut from (tools/make_sounds.py)\n\n" + "\n".join(old[k] for k in sorted(old)) + "\n")
    print("%d sounds, %.1f MB, %d missing" % (len(log), total / 1e6, bad))


main()
