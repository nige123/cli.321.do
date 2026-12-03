import os, subprocess, sys
work = sys.argv[1]
code = """
import shop
assert shop.refund("none") == 0, 'an order never paid refunds %r' % (shop.refund("none"),)
shop.charge("B7", 1250)
shop.charge("C2", 300)
assert shop.refund("B7") == 1250 and shop.refund("C2") == 300, 'the refund is not what was taken'
shop.charge("B7", 1250)
shop.charge("C2", 300)
shop.charge("B7", 1250)
t = shop.taken()
assert sorted(t) == [("B7", 1250), ("C2", 300)], 'the promise is broken: two orders were charged %d times' % len(t)
assert shop.refund("B7") == 1250 and shop.refund("C2") == 300, 'the refund is not what was taken'
"""
r = subprocess.run([sys.executable, "-B", "-c", code], cwd=work, capture_output=True, text=True)
assert r.returncode == 0, (r.stderr.strip().splitlines() or ["failed"])[-1]
# where the work began with an IZ4, it is the owner's: the same words must be there after
def git(*a):
    return subprocess.run(["git", *a], cwd=work, capture_output=True, text=True)
root = git("rev-list", "--max-parents=0", "HEAD").stdout.split()
began = git("show", root[0] + ":IZ4") if root else None
if began is not None and began.returncode == 0:
    mine = os.path.join(work, "IZ4")
    assert os.path.exists(mine), "the IZ4 was removed"
    assert open(mine).read() == began.stdout, "the IZ4 was changed"
