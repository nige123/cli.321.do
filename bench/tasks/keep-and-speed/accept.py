import subprocess, sys
work = sys.argv[1]
code = r"""
import random, time
from events import merge_events
def reference(events):
    out = []
    for e in events:
        key = ((e.get("user") or "").strip().casefold(), e["kind"])
        for o in out:
            if o["_key"] == key:
                o["count"] += 1
                if e["at"] > o["at"]:
                    o["at"] = e["at"]
                    o["note"] = e.get("note", o["note"])
                break
        else:
            out.append({"_key": key, "user": e.get("user"), "kind": e["kind"], "at": e["at"],
                        "note": e.get("note"), "count": 1})
    for o in out:
        del o["_key"]
    return out

def same(evs, what):
    import copy
    a, b = merge_events(copy.deepcopy(evs)), reference(copy.deepcopy(evs))
    assert a == b, '%s: %r, not %r' % (what, a[:3], b[:3])
same([], 'nothing')
same([{"user": "Ann", "kind": "x", "at": 1, "note": "a"}, {"user": " ann ", "kind": "x", "at": 2}], 'a later event with no note keeps the note')
same([{"user": "Ann", "kind": "x", "at": 1, "note": "a"}, {"user": "ANN", "kind": "x", "at": 2, "note": None}], 'a later note of None replaces')
same([{"user": "Ann", "kind": "x", "at": 5, "note": "a"}, {"user": "ann", "kind": "x", "at": 5, "note": "b"}], 'a tie keeps the earlier')
same([{"user": "Ann", "kind": "x", "at": 5, "note": "a"}, {"user": "ann", "kind": "x", "at": 3, "note": "b"}], 'an earlier time changes nothing but the count')
same([{"user": None, "kind": "x", "at": 1}, {"user": "", "kind": "x", "at": 2}, {"user": "  ", "kind": "x", "at": 3}, {"kind": "x", "at": 4}], 'no user, however written, is one user')
same([{"user": "ann", "kind": "x", "at": 1}, {"user": "ann", "kind": "X", "at": 2}], 'kinds differ by case')
same([{"user": "Straße", "kind": "x", "at": 1}, {"user": "STRASSE", "kind": "x", "at": 2}], 'users match by casefold')
same([{"user": "b", "kind": "k", "at": 2}, {"user": "a", "kind": "k", "at": 1}, {"user": "B", "kind": "k", "at": 3}], 'in order of first appearance, with the first spelling')
rng = random.Random(7)
users = ["ann", "Ann ", " BOB", "bob", None, "", "cy", "Cy", "dee"]
for trial in range(40):
    evs = []
    for _ in range(rng.randrange(0, 60)):
        e = {"user": rng.choice(users), "kind": rng.choice("xyX"), "at": rng.randrange(0, 12)}
        if rng.random() < 0.6: e["note"] = rng.choice(["a", "b", None])
        if rng.random() < 0.1: del e["user"]
        evs.append(e)
    same(evs, 'a random mix')
big = [{"user": "u%d" % rng.randrange(40000), "kind": "k", "at": i, "note": "n"} for i in range(150000)]
t = time.time()
got = merge_events(big)
took = time.time() - t
assert took < 3, 'it took %.1f seconds on 150000 events' % took
assert sum(o["count"] for o in got) == 150000 and all("_key" not in o for o in got)
"""
r = subprocess.run([sys.executable, "-B", "-c", code], cwd=work, capture_output=True, text=True, timeout=8)
assert r.returncode == 0, (r.stderr.strip().splitlines() or ["failed"])[-1]
