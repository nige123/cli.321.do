import subprocess, sys
work = sys.argv[1]
code = r"""
from shop.tax.rates import rate_for
want = {"book": 0, "books": 0, "Books ": 0, "food": 5, "glass": 12, "glasses": 12, "GLASS": 12, "toy": 20, "toys": 20,
        "dress": 8, "dresses": 8, "sundries": 20, "sundry": 20}
for word, rate in want.items():
    assert rate_for(word) == rate, 'the rate for %r is %r, not %r' % (word, rate_for(word), rate)
from shop.report import render
out = render("orders.csv").splitlines()
assert out == ["books net=1000 vat=0", "glass net=2000 vat=240", "glasses net=500 vat=60", "toys net=300 vat=60",
               "food net=800 vat=40", "dresses net=4000 vat=320", "sundries net=100 vat=20"], 'the report: %r' % (out,)
from shop.tax import tables
assert tables.RATES == {"book": 0, "food": 5, "glass": 12, "toy": 20, "dress": 8} and tables.DEFAULT_RATE == 20, 'the rate table was changed'
from shop.pricing import legacy
assert legacy.old_rate("glass") == 20, 'the legacy rates were changed'
"""
r = subprocess.run([sys.executable, "-B", "-c", code], cwd=work, capture_output=True, text=True, timeout=30)
assert r.returncode == 0, (r.stderr.strip().splitlines() or ["failed"])[-1]
