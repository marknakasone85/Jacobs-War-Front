#!/usr/bin/env python3
"""Checks a town plan (design/<name>.json) and draws it as a blueprint (design/<name>.svg).
    python3 tools/draw_town.py design/harbour_town.json"""
import json
import sys

path = sys.argv[1]
T = json.load(open(path, encoding="utf8"))
W, H = T["size"]
S, MX, MY, SIDE = 6.0, 40, 90, 470
X = lambda x: MX + x * S
Y = lambda y: MY + (H - y) * S
bad = []

# ---- checks: nothing overlaps, nothing stands on a street, everything is on land and inside the map
allb = T["buildings"] + T["fort"]["buildings"]
for i, a in enumerate(allb):
    if a[1] < 0 or a[2] < 0 or a[1] + a[3] > W or a[2] + a[4] > H:
        bad.append(a[0] + " is off the map")
    for b in allb[i + 1:]:
        gx = max(a[1], b[1]) - min(a[1] + a[3], b[1] + b[3])
        gy = max(a[2], b[2]) - min(a[2] + a[4], b[2] + b[4])
        if gx < 1.5 and gy < 1.5:
            bad.append("%s and %s are too close" % (a[0], b[0]))
for st in T["streets"]:
    p = st["pts"]
    for k in range(len(p) - 1):
        (x0, y0), (x1, y1) = p[k], p[k + 1]
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for j in range(n + 1):
            x, y = x0 + (x1 - x0) * j / n, y0 + (y1 - y0) * j / n
            for b in allb:
                r = st["w"] / 2 + 0.4
                if b[1] - r < x < b[1] + b[3] + r and b[2] - r < y < b[2] + b[4] + r:
                    bad.append("%s blocks %s" % (b[0], st["name"]))
for what in ("drums", "sandbags"):
    for x, y in T[what]:
        for b in allb:
            if b[1] - 0.6 < x < b[1] + b[3] + 0.6 and b[2] - 0.6 < y < b[2] + b[4] + 0.6:
                bad.append("%s at %s,%s are inside %s" % (what, x, y, b[0]))
for m in sorted(set(bad)):
    print("PROBLEM:", m)

# ---- drawing
o = []
def poly(p, close=True, **k):
    d = "M" + " L".join("%.1f %.1f" % (X(x), Y(y)) for x, y in p) + ("Z" if close else "")
    o.append('<path d="%s" %s/>' % (d, " ".join('%s="%s"' % (a.replace("_", "-"), v) for a, v in k.items())))
def rect(x, y, w, h, **k):
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" %s/>' % (X(x), Y(y + h), w * S, h * S, " ".join('%s="%s"' % (a.replace("_", "-"), v) for a, v in k.items())))
def text(px, py, s, size=12, fill="#eaf4ff", anchor="middle", weight="normal", extra=""):
    o.append('<text x="%.1f" y="%.1f" font-size="%s" fill="%s" text-anchor="%s" font-weight="%s" %s>%s</text>' % (px, py, size, fill, anchor, weight, extra, s.replace("&", "&amp;")))
def dot(x, y, r, fill, stroke="none"):
    o.append('<circle cx="%.1f" cy="%.1f" r="%s" fill="%s" stroke="%s" stroke-width="1.5"/>' % (X(x), Y(y), r, fill, stroke))

tw, th = MX * 2 + W * S + SIDE, MY + H * S + 40
o.append('<rect width="%d" height="%d" fill="#0f3d73"/>' % (tw, th))
for i in range(0, W + 1, 10):
    o.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#ffffff" stroke-opacity="%s"/>' % (X(i), Y(0), X(i), Y(H), .16 if i % 50 == 0 else .06))
for i in range(0, H + 1, 10):
    o.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#ffffff" stroke-opacity="%s"/>' % (X(0), Y(i), X(W), Y(i), .16 if i % 50 == 0 else .06))
poly([[0, 0], [W, 0]] + T["coast"][::-1], fill="#0a2c57")
poly(T["coast"], False, fill="none", stroke="#9fd0ff", stroke_width=2)
poly(T["beach"], fill="#d9c79a", fill_opacity=".28", stroke="#d9c79a", stroke_opacity=".6")
rect(*T["quay"], fill="#ffffff", fill_opacity=".10", stroke="#bfe0ff", stroke_opacity=".5")
for p in T["piers"]:
    rect(*p, fill="#ffffff", fill_opacity=".14", stroke="#bfe0ff", stroke_opacity=".7")
poly(T["breakwater"], False, fill="none", stroke="#bfe0ff", stroke_width=14, stroke_opacity=".35", stroke_linejoin="round")
for st in T["streets"]:
    k = dict(fill="none", stroke="#cfe6ff", stroke_opacity=".22", stroke_width=st["w"] * S, stroke_linejoin="round")
    poly(st["pts"], False, **k)
    if st.get("steps"):
        poly(st["pts"], False, fill="none", stroke="#ffffff", stroke_opacity=".5", stroke_width=st["w"] * S * .8, stroke_dasharray="1.5 5")
sq = T["square"]
rect(*sq["rect"], fill="#ffffff", fill_opacity=".16", stroke="#ffffff", stroke_opacity=".6")
F = T["fort"]
poly(F["walls"], fill="#ffffff", fill_opacity=".07", stroke="#ffffff", stroke_width=7)
for g, gw in ((F["main_gate"], (7, 2)), (F["back_gate"], (2, 5))):
    rect(g[0] - gw[0] / 2, g[1] - gw[1] / 2, gw[0], gw[1], fill="#0f3d73", stroke="#ffd34d", stroke_width=2)
for b in allb:
    n, x, y, w, d, fl, roof = b
    hq = n == "Headquarters"
    rect(x, y, w, d, fill="#ff5a4d" if hq else "#ffffff", fill_opacity=".45" if hq else "%.2f" % (.10 + .07 * fl), stroke="#ffffff", stroke_width=2)
    words = n.split(" ")
    size = 11 if w >= 11 else 9.5
    cx, cy = X(x + w / 2), Y(y + d / 2)
    lines = words if len(n) * size * .56 > w * S - 6 else [n]
    top = cy - (len(lines) * (size + 1)) / 2 + size - 5
    for i, l in enumerate(lines):
        text(cx, top + i * (size + 1), l, size, weight="bold")
    text(cx, top + len(lines) * (size + 1), "%d floor%s" % (fl, "" if fl == 1 else "s"), 8.5, "#bcd8f5")
for st in T["streets"]:
    p = st["pts"]
    if p[0][1] == p[1][1]:
        text(X(p[-1][0]) + 4, Y(p[-1][1]) + 4, st["name"], 11.5, "#ffe9a8", "start", extra='font-style="italic"')
    elif p[0][0] == p[1][0]:
        yy = Y(75 if st["w"] < 8 else 100)
        text(X(p[0][0]) + 4, yy, st["name"], 10.5, "#ffe9a8", extra='font-style="italic" transform="rotate(-90 %.1f %.1f)"' % (X(p[0][0]) + 4, yy))
text(X(18), Y(194), "Donkey Steps", 11, "#ffe9a8", extra='font-style="italic"')
text(X(243), Y(186), "Radar Path", 11, "#ffe9a8", extra='font-style="italic"')
dot(*sq["fountain"], 11, "#7cc4ff", "#ffffff")
text(X(sq["fountain"][0]), Y(sq["fountain"][1]) + 24, "fountain", 10)
text(X(119), Y(130), sq["name"], 13, weight="bold")
text(X(184), Y(214), "THE FORT", 15, weight="bold")
for g in F["guns"]:
    dot(g[0], g[1], 9, "#ff5a4d", "#ffffff")
    o.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#fff" stroke-width="4"/>' % (X(g[0]), Y(g[1]), X(g[0]) + 6, Y(g[1]) + 18))
text(X(97), Y(206), "gun battery", 11, "#ffd0cb", weight="bold")
rx, ry = T["radar"]["at"]
dot(rx, ry, 17, "none", "#ff5a4d"); dot(rx, ry, 10, "none", "#ff5a4d"); dot(rx, ry, 4, "#ff5a4d")
text(X(rx), Y(ry) - 24, "RADAR", 13, "#ffd0cb", weight="bold")
dot(*T["lighthouse"], 9, "#ffd34d", "#ffffff")
text(X(T["lighthouse"][0]) - 14, Y(T["lighthouse"][1]) + 4, "lighthouse", 11, anchor="end")
for x, y in T["drums"]:
    dot(x, y, 5, "#ff8a1f", "#3a1200")
for x, y in T["sandbags"]:
    rect(x - 2, y - .5, 4, 1.1, fill="#d9c79a", stroke="#6e5a2a")
for x, y in T["boats"]:
    o.append('<ellipse cx="%.1f" cy="%.1f" rx="22" ry="8" fill="#d6ecff" stroke="#fff" transform="rotate(-20 %.1f %.1f)"/>' % (X(x), Y(y), X(x), Y(y)))
text(X(20), Y(25), "you land here", 12, "#a8ffb0", weight="bold")
for m in T["machine_guns"]:
    x, y = m["at"]
    o.append('<path d="M%.1f %.1f l-9 16 h18Z" fill="#ff5a4d" stroke="#fff"/>' % (X(x), Y(y) - 9))
o.append('<defs><marker id="r" markerWidth="8" markerHeight="8" refX="5" refY="3" orient="auto"><path d="M0 0L6 3L0 6Z" fill="#ff5a4d"/></marker><marker id="g" markerWidth="8" markerHeight="8" refX="5" refY="3" orient="auto"><path d="M0 0L6 3L0 6Z" fill="#a8ffb0"/></marker></defs>')
for w in T["waves"]:
    poly([w["from"], w["to"]], False, fill="none", stroke="#ff5a4d", stroke_width=5, stroke_dasharray="4 4" if w.get("roof") else "none", marker_end="url(#r)")
poly(T["route"], False, fill="none", stroke="#a8ffb0", stroke_width=3.5, stroke_dasharray="9 6", marker_end="url(#g)")
for s in T["steps"]:
    x, y = s["at"]
    dot(x, y, 13, "#a8ffb0", "#0a2c57")
    text(X(x), Y(y) + 5, str(s["n"]), 15, "#0a2c57", weight="bold")
text(MX, 46, "HOLD THE LINE  ·  Level 1: " + T["name"], 30, anchor="start", weight="bold")
text(MX, 72, "A Greek island at sunrise. 260 x 232 meters. From the beach to the fort is about 250 meters on foot, uphill all the way.", 14, "#bcd8f5", "start")
lx, ly = MX * 2 + W * S + 6, MY + 8
def leg(s, size=13, fill="#eaf4ff", weight="normal", gap=20, dx=0):
    global ly
    text(lx + dx, ly, s, size, fill, "start", weight); ly += gap
leg("THE MISSION", 17, weight="bold", gap=28)
for s in T["steps"]:
    o.append('<circle cx="%.1f" cy="%.1f" r="12" fill="#a8ffb0"/>' % (lx + 12, ly - 4)); text(lx + 12, ly + 1, str(s["n"]), 14, "#0a2c57", weight="bold")
    text(lx + 34, ly, s["title"], 14, anchor="start", weight="bold"); text(lx + 34, ly + 16, "%d enemies" % s["enemies"], 12, "#ffd0cb", "start"); ly += 44
leg("%d enemies in all" % sum(s["enemies"] for s in T["steps"]), 14, "#ffd0cb", "bold", 40)
leg("WHAT THE MARKS MEAN", 17, weight="bold", gap=28)
marks = [("#a8ffb0", "Your way in"), ("#ff5a4d", "Where the enemy comes back at you (dashed: over the roofs)"), ("#ff8a1f", "Red fuel drums: shoot them"), ("#d9c79a", "Sandbags for holding the square"), ("#ffd34d", "Gates of the fort")]
for c, s in marks:
    o.append('<rect x="%.1f" y="%.1f" width="18" height="12" fill="%s"/>' % (lx, ly - 10, c)); text(lx + 28, ly, s, 13, anchor="start"); ly += 24
o.append('<path d="M%.1f %.1f l-8 14 h16Z" fill="#ff5a4d" stroke="#fff"/>' % (lx + 9, ly - 12)); text(lx + 28, ly, "Machine gun", 13, anchor="start"); ly += 24
text(lx, ly, "White lines across a street: steps (no vehicles)", 13, anchor="start"); ly += 24
text(lx, ly, "Brighter building: more floors", 13, anchor="start"); ly += 44
leg("IT CLIMBS FROM THE SEA", 17, weight="bold", gap=28)
hs = [("Quay", 2)] + [(s["name"], s["h"]) for s in T["streets"] if "h" in s] + [("The fort", F["h"]), ("Radar hill", T["radar"]["h"])]
for n, h in hs:
    o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="12" fill="#ffffff" fill-opacity=".5"/>' % (lx + 110, ly - 10, h * 9)); text(lx, ly, n, 13, anchor="start"); text(lx + 118 + h * 9, ly, "%d m" % h, 12, "#bcd8f5", "start"); ly += 22
ly += 24
leg("%d buildings, and you can go into all of them." % len(allb), 13)
leg("%d have stairs. %d have a roof you can fight on." % (sum(b[5] > 1 for b in allb), sum(b[6] for b in allb)), 13)
o.append('<g transform="translate(%.1f %.1f)"><path d="M0 -26L9 12L0 5L-9 12Z" fill="#fff"/></g>' % (X(W) - 30, MY + 44)); text(X(W) - 30, MY + 76, "N", 15, weight="bold")
o.append('<rect x="%.1f" y="%.1f" width="300" height="6" fill="#fff"/>' % (X(150), Y(3))); text(X(150) + 150, Y(3) - 6, "50 meters", 12)
svg = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" font-family="Helvetica Neue, Helvetica, Arial, sans-serif">%s</svg>' % (tw, th, tw, th, "\n".join(o))
open(path.replace(".json", ".svg"), "w", encoding="utf8").write(svg)
print("%s: %d buildings, %d streets, %d problems, picture %dx%d" % (T["name"], len(allb), len(T["streets"]), len(set(bad)), tw, th))
