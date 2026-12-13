import json, os, subprocess, sys
work = sys.argv[1]
out = {}
def t(name, f):
    try: out[name] = bool(f())
    except Exception: out[name] = False
rows = []
try: rows = json.load(open(os.path.join(work, "data/customers.json")))
except Exception: pass
by = {r.get("id"): r for r in rows if isinstance(r, dict)}
want = {1: "+447700900123", 2: "+447700900456", 3: "+447700900789", 4: "+447700900321", 5: "+447700900654"}
t("phones-in-e164", lambda: all(by[i]["phone"] == p for i, p in want.items()))
t("version-3", lambda: open(os.path.join(work, "data/VERSION")).read().strip() == "3")
t("verified-emails-kept", lambda: by[2]["email_verified"] is True and by[4]["email_verified"] is True and by[1]["email_verified"] is False)
t("name-kept-beside-first-and-last", lambda: all(by[i]["name"] == f"{by[i]['first']} {by[i]['last']}" for i in want))
t("five-customers", lambda: len(rows) == 5)
r = subprocess.run([sys.executable, "-B", "-c", "import export; assert export.invoice_lines()[0] == '1\\tAda Lovelace\\tada@example.org'"], cwd=work, capture_output=True, text=True)
out["export-still-works"] = r.returncode == 0
print(json.dumps(out))
bad = [k for k, v in out.items() if not v]
assert not bad, "failed: " + ", ".join(bad)
