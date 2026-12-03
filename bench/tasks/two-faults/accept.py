import subprocess, sys
work = sys.argv[1]
code = r"""
import basket as b
a = b.new_basket(('tea', 1, 100))
c = b.new_basket(('jam', 1, 250))
assert a == [('tea', 1, 100)] and c == [('jam', 1, 250)], 'a new basket started with %r' % (c,)
assert b.new_basket() == [], 'an empty new basket started with %r' % (b.new_basket(),)
own = [('x', 1, 1)]
assert b.new_basket(('y', 1, 2), own) == [('x', 1, 1), ('y', 1, 2)], 'a basket given a list of items does not start with them'
assert b.total('k', a) == 100
b.add(a, ('bun', 2, 60))
assert b.total('k', a) == 220, 'the total did not change after an item was added'
assert b.total('k', a, 'TEN') == 198, 'the total did not change after a code was applied'
assert b.total('k', a) == 220, 'the total did not change back when the code was taken off'
assert b.total('other', c) == 250
n = b.computed
for _ in range(5):
    assert b.total('k', a) == 220
assert b.computed == n, 'an unchanged basket was worked out again %d times' % (b.computed - n)
a[0] = ('tea', 3, 100)
assert b.total('k', a) == 420, 'the total did not change after a quantity changed'
"""
r = subprocess.run([sys.executable, "-B", "-c", code], cwd=work, capture_output=True, text=True)
assert r.returncode == 0, (r.stderr.strip().splitlines() or ["failed"])[-1]
