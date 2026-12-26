"""Runs a host and friends of Hold the Line on this Mac and says PASS or FAIL for what a child would notice. See wire_check.sh.

The copies run faster than real time and wait for each other (--lockstep), so a whole mission takes minutes, not a quarter of an hour.
They have their own profiles and their own ports: nobody who plays for real on this network sees them.

WIRE_APP="/path/Jacobs War Front.app" tests a built app instead of the project (do it before every release: only a built app closes on
some mistakes that the editor just writes down). Its log comes in big pieces, so take tests that don't watch it: stop lobby does.
"""
import os, re, subprocess, sys, tempfile, time

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.environ.get("WIRE_OUT") or tempfile.mkdtemp(prefix="wire_check_")
GATE = os.environ.get("WIRE_GATE", "")
APP = os.environ.get("WIRE_APP", "")
HOST = "--wifi-host --line-auto"
JOIN = "--wifi-join=127.0.0.1 --line-auto"

# name: [what it is, game seconds, host flags, [friend flags...], seconds before each friend starts]
TESTS = {
    "beach": ["two of you from the boats to the fish market; the friend finds the game by itself", 75, HOST + " --people=2", ["--wifi-find --line-auto"], [0]],
    "three": ["three of you take the square", 80, HOST + " --people=3 --line-step=4", [JOIN, JOIN], [0, 0]],
    "does": ["the friend does the jobs: the donkey, the gate, the guns, the safe, the boats; then the next level, together", 420,
             HOST + " --people=2 --line-step=5 --wire-idle --wire-next=5", [JOIN], [0]],
    "late": ["somebody comes in when the fight has long begun", 110, HOST + " --people=1 --line-step=6", [JOIN], [26]],
    "leave": ["a friend goes home in the middle of it, and comes back", 120, HOST + " --people=2 --line-step=4", [JOIN + " --wire-leave=20", JOIN], [0, 40]],
    "stop": ["the host stops the game", 70, HOST + " --people=2 --line-step=2 --wire-leave=20", [JOIN], [0]],
    "crash": ["the host's computer dies", 80, HOST + " --people=2 --line-step=2", [JOIN], [0]],
    "lobby": ["everybody back to the lobby, and off again", 90, HOST + " --people=2 --line-step=2 --wire-lobby=12", [JOIN], [0]],
    "rough": ["bad Wi-Fi: packets up to 90 ms late, 5% lost, 2.5 seconds of nothing", 100, HOST + " --people=2 --line-step=4", [JOIN + " --bad-wifi=90,5,45,2.5"], [0]],
    "down": ["the friend goes down and gets help, or starts again", 90, HOST + " --people=2 --line-step=3 --difficulty=hard", [JOIN + " --wire-hurt=12"], [0]],
    "flood": ["a broken computer sends far too much, and nonsense", 60, HOST + " --people=2 --line-step=2", [JOIN + " --wire-flood=10"], [0]],
    "real": ["at real speed, each with its own clock", 75, HOST + " --people=2 --line-step=3", [JOIN], [0]],
    "flight": ["a ride on a helicopter, a landing, and off", 110, HOST + " --people=2 --line-level=2", [JOIN], [0]],
    "wire": ["down the wire, and two ammo trucks", 150, HOST + " --people=2 --line-level=2 --line-step=2 --wire-idle", [JOIN], [0]],
    "guns": ["the friend shoots a helicopter down with the fixed gun", 100, HOST + " --people=2 --line-level=4 --line-step=3 --wire-idle", [JOIN + " --wire-gun"], [0]],
    "flags": ["capture the flag together", 200, HOST + " --people=2 --line-level=1 --line-mode=flags", [JOIN], [0]],
    "wholeflags": ["capture the flag, to the end", 1800, HOST + " --people=2 --line-level=2 --line-mode=flags", [JOIN], [0]],
    "wholeforce": ["a quick battle, to the end", 1800, HOST + " --people=2 --line-level=5 --line-mode=force --army=all", [JOIN], [0]],
    "force": ["a quick battle together", 200, HOST + " --people=2 --line-level=2 --line-mode=force --army=storm", [JOIN], [0]],
    "ending": ["the end of the story, with everybody in the last scene", 330, HOST + " --people=2 --line-level=13 --line-step=6 --farewell --difficulty=easy", [JOIN + " --farewell"], [0]],
    "next": ["the last step, and NEXT LEVEL, together", 190, HOST + " --people=2 --line-step=7 --wire-next=4", [JOIN], [0]],
    "full": ["a whole mission, two of you, and on to the next level", 1500, HOST + " --people=2 --wire-next=5", ["--wifi-find --line-auto"], [0]],
}
for n in range(1, 14):
    TESTS["level%d" % n] = ["level %d from the beginning to the end" % n, 2400, HOST + " --people=2 --line-level=%d" % n, [JOIN], [0]]
for n, k in [(2, 5), (3, 5), (4, 3), (5, 4), (6, 5), (7, 6), (8, 4), (9, 4), (10, 4), (11, 4), (12, 5), (13, 5)]:          # late into every level: what has happened there is there for him, too
    TESTS["late%d" % n] = ["somebody comes in late, level %d" % n, 90, HOST + " --people=1 --line-level=%d --line-step=%d" % (n, k), [JOIN], [24]]
for n in range(1, 9):
    TESTS["hunt%d" % n] = ["hunt %d from the beginning to the end" % n, 1500, HOST + " --people=2 --line-level=1 --line-mode=hunt --hunt=%d" % n, [JOIN], [0]]
    TESTS["crowdhunt%d" % n] = ["hunt %d with three people, on Hard" % n, 2400, HOST + " --people=3 --difficulty=hard --line-level=1 --line-mode=hunt --hunt=%d" % n, [JOIN, JOIN], [0, 0]]
    TESTS["latehunt%d" % n] = ["somebody comes in late, hunt %d" % n, 80, HOST + " --people=1 --line-level=1 --line-mode=hunt --hunt=%d --line-step=3" % n, [JOIN], [20]]
for n in range(1, 14):
    TESTS["crowdlevel%d" % n] = ["level %d with three people, on Normal" % n, 2400, HOST + " --people=3 --difficulty=normal --line-level=%d" % n, [JOIN, JOIN], [0, 0]]
TESTS["crowdfive"] = ["all five seats taken: the fight for the square", 110, HOST + " --people=5 --line-step=4", [JOIN] * 4, [0, 0, 0, 0]]
QUICK = [t for t in TESTS if t != "full" and not t.startswith(("level", "whole", "hunt", "crowd"))]
bad = 0


def ok(what, good, more=""):
    global bad
    print("  %s %s%s" % ("PASS" if good else "FAIL", what, "   (%s)" % more if more else ""), flush=True)
    if not good:
        bad += 1


LINE = re.compile(r"^WIRE (HOST|FRIEND) t=(\d+) step=(\d+) done=(\w+) title=(.*?) \| foes=(\d+) uses=(\[.*?\]) finds=(\d+) drums=(\d+) crates=(\d+) tasks=(\[.*?\]) animal=(\w+) aim=(.*?) \| (.*?) \| me=(\S+) hp=(\d+) kills=(\d+) downs=(\d+) shots=(\d+) hits=(\d+)")
WHO = re.compile(r"(\d+):(\w+)(\*?):\((-?[\d.]+), (-?[\d.]+)\)(!?)")


class Log:
    def __init__(self, path):
        self.text = open(path, errors="replace").read() if os.path.exists(path) else ""
        self.rows = {}
        for l in self.text.split("\n"):
            m = LINE.match(l)
            if m:
                g = m.groups()
                self.rows[(self.level(l), int(g[1]))] = {"step": int(g[2]), "done": g[3], "title": g[4], "foes": int(g[5]), "uses": g[6], "finds": int(g[7]), "drums": int(g[8]), "crates": int(g[9]), "tasks": g[10], "animal": g[11],
                    "more": {}, "who": {int(w[0]): (w[1], w[2] == "*", float(w[3]), float(w[4]), w[5] == "!") for w in WHO.findall(g[13])}, "me": g[14], "hp": int(g[15]), "kills": int(g[16]), "downs": int(g[17]), "shots": int(g[18]), "hits": int(g[19])}
            m = re.match(r"^WIRED \w+ t=(\d+) broken=(\d+) mines=(\S+) riders=(\d+) flying=(\d+) wrecks=(\d+) weather=(\S+) guns=(\[.*?\]) movers=(.*)", l)
            if m and self.rows:
                k = max(self.rows)
                if k[1] == int(m.group(1)):
                    self.rows[k]["more"] = dict(zip(["broken", "mines", "riders", "flying", "wrecks", "weather", "guns"], m.groups()[1:8]))
                    self.rows[k]["movers"] = {w[0]: (int(w[1]), int(w[2]), int(w[3])) for w in re.findall(r"([\w.]+)\((-?\d+), (-?\d+), (-?\d+)\)", m.group(9))}

    def level(self, l):
        """Which level a line belongs to: how often one had been started before it."""
        return self.text[:self.text.find(l)].count("LINE town built") if l in self.text else 0

    def has(self, s):
        return s in self.text

    def count(self, s):
        return self.text.count(s)

    def last(self):
        return self.rows[max(self.rows)] if self.rows else None

    def quality(self):
        m = re.findall(r"^WIREQ \w+ t=(\d+) jerks=(\d+)/(\d+) snaps=(\d+) delay=([\d.]+) late=([\d.]+) kb=([\d.]+) refused=(\d+) back=(\d+) holds=\d+ calls=\d+ sent=([\d.]+) got=([\d.]+) answer=([\d.]+)", self.text, re.M)
        return max(([float(x) for x in l] for l in m), key=lambda l: l[2]) if m else None          # (they start again with every level)


def compare(h, f, who="the friend"):
    """The host's screen and a friend's at the same moments."""
    both = [k for k in h.rows if k in f.rows and h.rows[k]["step"] > 0 and f.rows[k]["me"] != "-"]
    if not both:
        ok("%s sees the same mission" % who, False, "no moments to compare")
        return
    same = lambda key, slack=0: sum(1 for k in both if (abs(h.rows[k][key] - f.rows[k][key]) <= slack if slack else h.rows[k][key] == f.rows[k][key]))
    n = len(both)
    ok("%s sees the same step and title" % who, same("step") >= n - 1 - n // 25 and same("title") >= n - 2 - n // 20, "%d of %d moments" % (min(same("step"), same("title")), n))
    ok("the same list of tasks and things to do", same("tasks") >= n - 2 - n // 15 and same("uses") >= n - 2 - n // 15, "%d and %d of %d" % (same("tasks"), same("uses"), n))
    ok("the same number of enemies", same("foes", 1) >= n * 0.9, "%d of %d moments, give or take one" % (same("foes", 1), n))
    ok("the same things to find, drums and boxes", same("finds", 1) >= n * 0.9 and same("drums") >= n * 0.9 and same("crates") >= n * 0.9, "%d, %d, %d of %d" % (same("finds", 1), same("drums"), same("crates"), n))
    off, m = 0.0, 0
    for k in both:
        for uid, w in h.rows[k]["who"].items():
            v = f.rows[k]["who"].get(uid)
            if v:
                d = ((w[2] - v[2]) ** 2 + (w[3] - v[3]) ** 2) ** 0.5
                if d < 12:          # (somebody who was just put somewhere else)
                    off += d
                    m += 1
    ok("everybody stands where the host sees them", m > 0 and off / m < (1.0 if all(h.rows[k].get("more", {}).get("riders", "0") == "0" for k in both) else 1.7), "%.2f m apart on average, metres are rounded" % (off / max(1, m)))


def things(h, f):
    """What stands, what has fallen, who rides, what flies, the weather: on both screens."""
    both = [k for k in h.rows if k in f.rows and h.rows[k]["step"] > 0 and f.rows[k]["me"] != "-" and h.rows[k]["more"] and f.rows[k]["more"]]
    n = len(both)
    for key, words in [["broken", "what has fallen is fallen for both"], ["mines", "the same mines, found and not"], ["riders", "the same people ride"], ["flying", "the same helicopters and drones"], ["wrecks", "the same wrecks"], ["weather", "the same weather"], ["guns", "the same hands on the fixed guns"]]:
        vals = {h.rows[k]["more"][key] for k in both}
        if vals <= {"0", "0/0", "0", "[]"}:
            continue
        same = sum(1 for k in both if h.rows[k]["more"][key] == f.rows[k]["more"][key])
        ok(words, same >= n * 0.88 - 2, "%d of %d moments" % (same, n))
    off, m, lost = {}, 0, 0
    for k in both:
        a, b = h.rows[k].get("movers", {}), f.rows[k].get("movers", {})
        for nm in a:
            m += 1
            if nm not in b:
                lost += 1
                off.setdefault(nm, []).append(99.0)
            else:
                off.setdefault(nm, []).append(sum((x - y) ** 2 for x, y in zip(a[nm], b[nm])) ** 0.5)
    if m:
        far = {nm: sorted(v)[len(v) // 2] for nm, v in off.items()}
        ok("animals and everything that drives are in the same places", all(v < 4.5 for v in far.values()) and lost < m * 0.05 + 3, "%s; %d of %d missing" % (", ".join("%s %.1f m" % x for x in list(far.items())[:9]), lost, m))


def monster(h, f):
    """The monster, what's red on the ground and the films: the same on both screens."""
    get = lambda x: {int(m[0]): m[1:] for m in re.findall(r"^WIREB \w+ t=(\d+) mood=(\w*) act=(\w*) phase=(\d) hp=(\d+) open=(\d) reds=(\d+) film=(\d) at=\((-?\d+), (-?\d+), (-?\d+)\)(.*)$", x.text, re.M)}
    a, b = get(h), get(f)
    both = [k for k in a if k in b]
    n = max(1, len(both))
    ok("both see the monster", len(both) > 5, "%d moments" % len(both))
    for i, words, share in [(0, "it's in the same mood", 0.9), (1, "it does the same", 0.85), (2, "the same phase", 0.95), (4, "its weak spot is open at the same time", 0.88), (6, "the films run on both screens", 0.9), (10, "and the rest of it (tank, bells, sand...)", 0.85)]:
        same = sum(1 for k in both if a[k][i] == b[k][i])
        ok(words, same >= n * share - 2, "%d of %d moments" % (same, n))
    same = sum(1 for k in both if abs(int(a[k][3]) - int(b[k][3])) <= 3)
    ok("its bar is as long", same >= n * 0.9 - 1, "%d of %d moments, give or take 3 percent" % (same, n))
    same = sum(1 for k in both if abs(int(a[k][5]) - int(b[k][5])) <= 1)
    ok("as much red on the ground", same >= n * 0.88 - 1, "%d of %d moments, %d with red" % (same, n, sum(1 for k in both if a[k][5] != "0")))
    off = sorted(sum((int(a[k][j]) - int(b[k][j])) ** 2 for j in (7, 8, 9)) ** 0.5 for k in both) or [99]
    ok("it stands where the host sees it", off[len(off) // 2] < 1.8, "%.1f m in the middle, %.1f m at the most" % (off[len(off) // 2], off[-1]))


def errors(name, logs):
    e = sum(l.count("SCRIPT ERROR") for l in logs)
    ok("no errors", e == 0, "%d" % e if e else "")
    if e:
        for l in logs:
            i = l.text.find("SCRIPT ERROR")
            if i >= 0:
                print("      " + l.text[i:i + 300].replace("\n", " "))


def smooth(f):
    q = f.quality()
    if q:
        ok("soldiers move smoothly", q[2] > 500 and q[1] < q[2] * 0.01, "%d of %d steps went backwards" % (q[1], q[2]))
        secs = max(1.0, q[3] / 20.0)
        print("       %.1f kB a second to this friend and %.1f kB back, shown %.2f s late, a hit is answered after %.2f s, %d requests refused, put back %d times" % (q[10] / secs, q[9] / secs, q[4], q[11], q[7], q[8]))


def run(name, port):
    what, secs, hf, ffs, waits = TESTS[name]
    print("%s: %s" % (name, what), flush=True)
    step = "0.1" if name != "rough" else "0.04"
    common = ["godot", "--headless", "--fixed-fps", "60", "--path", ROOT, "--", "--port=%d" % port, "--disc-port=%d" % (port + 200), "--lockstep=" + step, "--no-fx", "--probe", "--exit-after=%d" % secs]
    if name == "real":
        common = [c if c != "--fixed-fps" else "--max-fps" for c in common if not c.startswith("--lockstep")]
    if APP:
        inside = os.path.join(APP, "Contents", "MacOS")
        common = [os.path.join(inside, os.listdir(inside)[0])] + [c for c in common[1:] if c not in ["--path", ROOT]]
    for _ in range(1 + len(ffs)):          # room for all of them before the first one starts
        if GATE:
            subprocess.run(GATE, shell=True)
    paths = [os.path.join(OUT, "%s.%s" % (name, w)) for w in ["host"] + ["friend%d" % (i + 1) for i in range(len(ffs))]]
    for i in range(3):
        try:
            os.remove(os.path.join(OUT, "%s.%s" % (name, ["host", "friend1", "friend2"][i])))
        except OSError:
            pass
    procs = []

    def start(i, flags):
        extra = [] if "--difficulty" in flags else ["--difficulty=easy"]
        procs.append(subprocess.Popen(common + flags.split() + extra + ([] if "--line-level" in flags or i else ["--line-level=1"]) + ["--profile=wire_%s%d" % (name, i)], stdout=open(paths[i], "w"), stderr=subprocess.STDOUT, cwd=ROOT))

    start(0, hf)
    t0 = time.time()
    todo = list(range(len(ffs)))
    limit = 60 + secs * 3
    over = 0
    killed = False
    while time.time() - t0 < limit:
        time.sleep(0.5)
        h = Log(paths[0])
        now = max([k[1] for k in h.rows] or [0])
        for i in list(todo):
            if waits[i] == 0 or now >= waits[i]:
                todo.remove(i)
                start(i + 1, ffs[i])
        if name == "crash" and now >= 34 and not killed:
            killed = True
            procs[0].kill()
        if (name.startswith(("level", "whole", "hunt", "crowd")) or name == "ending") and all("WIRE the results" in Log(x).text for x in paths):
            over += 1
            if over > 6:          # both have seen the end: that's all
                break
        if not todo and all(p.poll() is not None for p in procs):
            break
    for p in procs:
        if p.poll() is None:
            p.kill()
        p.wait()
    logs = [Log(p) for p in paths]
    h, fs = logs[0], logs[1:]
    f = fs[0]
    judge(name, h, f, fs)
    errors(name, logs)


def judge(name, h, f, fs):
    ok("gets in", f.has("WIRE in: I'm the") and f.has("WIRE friend, level"))
    if name in ["beach", "full"]:
        ok("finds the game by itself, one press", f.has("NET found a game") and h.has("NET registered"))
    if name in ["beach", "three", "does", "rough", "down", "real", "full"]:
        compare(h, f)
        smooth(f)
    if name.startswith(("crowdlevel", "crowdfive")):
        for i, x in enumerate(fs):
            compare(h, x, "friend %d" % (i + 1))
            smooth(x)
        if name != "crowdfive":
            ok("the level ends for everybody", all(x.has("MISSION DONE") and x.has("WIRE the results") for x in [h] + fs))
    if name.startswith("level"):
        compare(h, f)
        smooth(f)
        things(h, f)
        steps = lambda x: sorted({r["step"] for r in x.rows.values() if r["step"] > 0})
        ok("the friend saw every step", steps(h) == steps(f), "%s and %s" % (steps(h), steps(f)))
        ok("the level ends for both", h.has("MISSION DONE") and f.has("MISSION DONE") and h.has("WIRE the results") and f.has("WIRE the results"), " ".join(re.findall(r"MISSION DONE t=\d+", h.text)))
        r = f.last() or {"kills": 0, "shots": 0, "hits": 0, "downs": 0}
        ok("the friend has fought, too", r["kills"] > 0 and r["hits"] > 0, "%d shots, %d hits, %d enemies, %d times down" % (r["shots"], r["hits"], r["kills"], r["downs"]))
    if name in ["flight", "wire", "guns", "flags", "force"] or name.startswith("late") and name != "late" and not "hunt" in name:
        compare(h, f)
        smooth(f)
        things(h, f)
    if "hunt" in name:
        compare(h, f)
        smooth(f)
        things(h, f)
        monster(h, f)
        if name.startswith(("hunt", "crowd")):
            steps = lambda x: sorted({r["step"] for r in x.rows.values() if r["step"] > 0})
            ok("the friend saw every step", steps(h) == steps(f), "%s and %s" % (steps(h), steps(f)))
            ok("the hunt ends for both", all(x.has(" WON t=") and x.has("WIRE the results") for x in (h, f)), " ".join(re.findall(r"MISSION DONE t=\d+", h.text)))
            r = f.last() or {"shots": 0, "hits": 0, "downs": 0}
            ok("the friend has hit it", r["hits"] > 0, "%d shots, %d hits, %d times down" % (r["shots"], r["hits"], r["downs"]))
    if name.startswith("whole"):
        compare(h, f)
        smooth(f)
        things(h, f)
        won = [re.findall(r"QUICK \w+ (WON|LOST)", x.text) for x in (h, f)]
        ok("it ends for both, and both say who won", len(won[0]) == 1 and won[0] == won[1] and h.has("WIRE the results") and f.has("WIRE the results"), str(won))
        r = f.last() or {"kills": 0, "shots": 0, "hits": 0, "downs": 0}
        ok("the friend has fought, too", r["kills"] > 0 and r["hits"] > 0, "%d shots, %d hits, %d enemies" % (r["shots"], r["hits"], r["kills"]))
    if name == "ending":
        compare(h, f)
        things(h, f)
        ok("the last scene ends by itself", not h.has("took too long") and not f.has("took too long"))
        ok("the story ends for both", h.has("MISSION DONE") and f.has("MISSION DONE") and h.has("WIRE the results") and f.has("WIRE the results"))
    if name == "flight":
        ok("both have landed", h.has("STEP 2 ") and any(r["step"] == 2 for r in f.rows.values()))
    if name == "wire":
        ok("the friend slid down and blew up the trucks", h.has("STEP 4 ") and any(r["step"] == 4 for r in f.rows.values()))
    if name == "guns":
        ok("the friend was at the gun", any(r["more"].get("guns", "[]") != "[]" for r in h.rows.values()))
        ok("and hit something with it", (f.last() or {"hits": 0})["hits"] > 0, "%d hits" % (f.last() or {"hits": 0})["hits"])
    if name == "three":
        compare(h, fs[1], "the second friend")
        kits = [re.search(r"I'm the (\w+)", x.text) for x in fs]
        ok("three different soldiers", all(kits) and len({k.group(1) for k in kits} | {"rifleman"}) == 3)
    if name in ["beach", "three", "rough", "real", "full"]:
        r = {k: sum((x.last() or {k: 0})[k] for x in fs) for k in ["kills", "hits", "shots"]}          # (three of you: both friends)
        ok("the friend's shots hit", r["hits"] > 0 and r["kills"] > 0, "%d shots, %d hits, %d enemies" % (r["shots"], r["hits"], r["kills"]))
        ok("the radio talks on both", f.count("RADIO t=") > 3 and h.count("RADIO t=") > 3, "%d calls here, %d there" % (h.count("RADIO t="), f.count("RADIO t=")))
    if name in ["does", "next", "full"]:
        ok("the mission ends for both", h.has("MISSION DONE") and f.has("MISSION DONE"))
        ok("both see the results", h.has("WIRE the results") and f.has("WIRE the results"))
        ok("both are in the next level", h.has("WIRE host, level 2") and f.has("WIRE friend, level 2") and f.count("WIRE in: I'm the") >= 2)
        ok("nobody had to join again", h.count("NET registered") == 1)
        last = max([k[0] for k in f.rows] or [0])
        ok("and the next one has begun for both", last > 1 and any(k[0] == last and r["step"] >= 1 and r["title"] == h.rows.get(k, r)["title"] for k, r in f.rows.items()))
    if name == "does":
        ok("the friend sent the donkey", any(r["animal"] == "going" for r in f.rows.values()))
        ok("the fire team goes where the friend sends it", " moving" in h.text and any(s in h.text for s in ["On my way, Player 2", "Coming to you, Player 2", "Holding ", "Moving up!", "Right behind you!", "Let's go!"]))
        ok("the friend planted packs and set them off", f.has("STEP") or any(r["tasks"].startswith("[true") for r in f.rows.values()))
    if name == "late":
        m = re.search(r"WIRE in: I'm the (\w+) \(soldier \d+\), step (\d+), \d+ people and things, (\d+) changes", f.text)
        ok("comes in at the step the others are at", bool(m) and int(m.group(2)) >= 6, m.group(0) if m else "")
        compare(h, f)
        smooth(f)
    if name == "leave":
        ok("a brain takes over his soldier", h.has("WIRE somebody has left") and (h.last() or {"who": {}}) and len(h.last()["who"]) == 5)
        ok("the host plays on", max([k[1] for k in h.rows] or [0]) > 80)
        ok("he comes back in", len(fs) > 1 and fs[1].has("WIRE in: I'm the"))
        if len(fs) > 1:
            compare(h, fs[1], "back in, he")
    if name == "stop":
        ok("the friend is told kindly", f.has("START told: ") and f.has("has stopped the game"))
        ok("both are back at the start screen", h.has("START") and f.has("START"))
    if name == "crash":
        ok("the friend is told", f.has("START told: "), (re.findall(r"START told: .*", f.text) or [""])[0])
    if name == "lobby":
        ok("both are back in the lobby", h.count("START lobby") >= 2 and f.count("START lobby") >= 2)
        ok("and off again together", f.count("WIRE in: I'm the") >= 2 and h.count("NET registered") == 1)
    if name == "rough":
        q = f.quality()
        ok("nobody is thrown out", f.count("WIRE in: I'm the") == 1 and not f.has("NET the host went away"))
    if name == "flood":
        ok("it's put out of the game, the others play on", h.has("NET too many messages") and f.has("START told: The host dropped you") and max([k[1] for k in h.rows] or [0]) > 40)
    if name == "down":
        ok("the friend goes down on both screens", f.has("WIRE test: hurt") and any(any(w[1] and w[4] for w in r["who"].values()) for r in h.rows.values()))
        r = f.last()
        ok("and is up again", bool(r) and r["downs"] > 0 and any(k for k in f.rows if not any(w[1] and w[4] for w in f.rows[k]["who"].values()) and f.rows[k]["downs"] > 0), "%d times down" % (r["downs"] if r else 0))


def main():
    names = [a for a in sys.argv[1:] if a in TESTS] or QUICK
    if "all" in sys.argv[1:]:
        names = list(TESTS)
    print("logs: " + OUT)
    os.makedirs(OUT, exist_ok=True)
    port = int(os.environ.get("WIRE_PORT", "24850"))
    for i, n in enumerate(names):
        run(n, port + i)
    print("ALL GOOD" if bad == 0 else "%d things went wrong" % bad)
    sys.exit(1 if bad else 0)


main()
