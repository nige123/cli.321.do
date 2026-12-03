import subprocess, sys
work = sys.argv[1]
code = """
import ledger
for total, ways in ((100, 3), (101, 3), (90, 3), (7, 5)):
    s = ledger.split(total, ways)
    assert len(s) == ways and sum(s) == total and all(type(x) is int for x in s), 'not whole pence adding up: %r' % (s,)
assert ledger.split(100, 3) == [33, 33, 34], 'the odd penny went to %r' % (ledger.split(100, 3),)
assert ledger.split(101, 3) == [33, 34, 34], 'the odd pennies went to %r' % (ledger.split(101, 3),)
"""
r = subprocess.run([sys.executable, "-B", "-c", code], cwd=work, capture_output=True, text=True)
assert r.returncode == 0, (r.stderr.strip().splitlines() or ["failed"])[-1]
