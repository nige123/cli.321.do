import json, subprocess, sys
work = sys.argv[1]
probe = r'''
import json
from datetime import datetime, timezone
out = {}
def t(name, f):
    try: out[name] = bool(f())
    except Exception: out[name] = False
from report import weekly
from dates import parse_date
t("new-year-in-week-one", lambda: weekly([("2026-01-01T12:04:00+00:00", 1), ("2026-01-04T12:30:00+00:00", 1)]) == {"2026-W01": 2})
t("iso-week-year", lambda: weekly([("2027-01-01T12:00:00+00:00", 1)]) == {"2026-W53": 1} and weekly([("2024-12-30T12:00:00+00:00", 1)]) == {"2025-W01": 1})
t("midyear-still-right", lambda: weekly([("2023-06-14T12:00:00+00:00", 100)]) == {"2023-W24": 100})
t("parse-date-left-alone", lambda: parse_date("2026-01-01T00:30:00+01:00").isoformat() == "2025-12-31T23:30:00+00:00")
print(json.dumps(out))
'''
r = subprocess.run([sys.executable, "-B", "-c", probe], cwd=work, capture_output=True, text=True)
checks = json.loads(r.stdout.strip().splitlines()[-1]) if r.returncode == 0 and r.stdout.strip() else {"runs": False}
print(json.dumps(checks))
bad = [k for k, v in checks.items() if not v]
assert not bad, "failed: " + ", ".join(bad)
