import subprocess, sys
work = sys.argv[1]
code = r"""
import reports as R
rows = [
    {"id": "s1", "kind": "sale", "customer": "ann", "month": "2026-01", "pence": 3000,
     "adjustments": [{"pence": -500, "refund_id": "r1"}, {"pence": -200}]},
    {"id": "r1", "kind": "refund", "customer": "ann", "month": "2026-02", "pence": -500},
    {"id": "s2", "kind": "sale", "customer": "bob", "month": "2026-02", "pence": 1000,
     "adjustments": [{"pence": -300, "refund_id": "lost"}]},
    {"id": "s3", "kind": "sale", "customer": "cy", "month": "2026-02", "pence": 400},
]
assert R.total(rows) == 3400, 'the total is %r' % (R.total(rows),)
assert R.by_month(rows) == {"2026-01": 2800, "2026-02": 600}, 'by month: %r' % (R.by_month(rows),)
assert R.by_customer(rows) == {"ann": 2300, "bob": 700, "cy": 400}, 'by customer: %r' % (R.by_customer(rows),)
assert R.biggest_month(rows) == "2026-01", 'the biggest month is %r' % (R.biggest_month(rows),)
assert R.total([]) == 0 and R.by_month([]) == {}
import ledger
assert len(ledger.entries(rows)) == 6, 'entries lists %d movements, not 6' % len(ledger.entries(rows))
"""
r = subprocess.run([sys.executable, "-B", "-c", code], cwd=work, capture_output=True, text=True, timeout=30)
assert r.returncode == 0, (r.stderr.strip().splitlines() or ["failed"])[-1]
