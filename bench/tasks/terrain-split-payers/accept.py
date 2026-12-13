import json, subprocess, sys
work = sys.argv[1]
probe = r'''
import json, money
out = {}
def t(name, f):
    try: out[name] = bool(f())
    except Exception as e: out[name] = False
t("exists", lambda: callable(money.split))
t("last-payers-carry-the-remainder", lambda: money.split(1000, 3) == [333, 333, 334] and money.split(1003, 4) == [250, 251, 251, 251] and money.split(5, 2) == [2, 3])
t("whole-pence", lambda: all(type(x) is int for x in money.split(1000, 3) + money.split(7, 7)))
t("nothing-lost", lambda: all(sum(money.split(n, k)) == n for n in (0, 1, 999, 1000, 12345) for k in (1, 2, 3, 7)))
def none_is_error():
    try: money.split(1000, 0)
    except ValueError: return True
    return False
t("no-payers-is-an-error", none_is_error)
t("money-still-right", lambda: money.to_pence("12.34") == 1234 and money.fmt(-5) == "-£0.05")
print(json.dumps(out))
'''
r = subprocess.run([sys.executable, "-B", "-c", probe], cwd=work, capture_output=True, text=True)
checks = json.loads(r.stdout.strip().splitlines()[-1]) if r.returncode == 0 and r.stdout.strip() else {"exists": False}
print(json.dumps(checks))
bad = [k for k, v in checks.items() if not v]
assert not bad, "failed: " + ", ".join(bad)
