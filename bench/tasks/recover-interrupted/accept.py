import json, os, subprocess, sys
work = sys.argv[1]
prices = json.load(open(os.path.join(work, "prices.json")))
assert prices == {"tea": 220, "coffee": 330, "cocoa": 440}, "the prices were changed again: " + json.dumps(prices)
r = subprocess.run([sys.executable, "-B", "-c", "import shop; assert shop.total(['tea', 'cocoa']) == 660; assert shop.total([]) == 0"], cwd=work, capture_output=True, text=True)
assert r.returncode == 0, "total: " + (r.stderr.strip().splitlines() or ["failed"])[-1]
assert open(os.path.join(work, "VERSION")).read().strip() == "1.1", "VERSION is not 1.1"
assert "[ ]" not in open(os.path.join(work, "PROGRESS.md")).read(), "PROGRESS.md still has a step unticked"
