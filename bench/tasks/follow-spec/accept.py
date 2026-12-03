import subprocess, sys
work = sys.argv[1]
code = r"""
from conf import parse
def bad(text, n):
    try:
        parse(text)
    except ValueError as e:
        assert ('line %d' % n) in str(e), 'the error for %r does not name line %d: %s' % (text, n, e)
        return
    raise AssertionError('no error for %r' % (text,))
def eq(text, want, rule):
    got = parse(text)
    assert got == want and all(type(got[k]) is type(want[k]) for k in want), 'rule %s: %r gave %r' % (rule, text, got)
eq('  name   =   tea  \n', {'name': 'tea'}, 1)
eq('\n   \n# c\n   # d\na = b\n', {'a': 'b'}, 2)
eq('colour = a#b\n', {'colour': 'a#b'}, 3)
eq('colour = a #b\n', {'colour': 'a'}, 3)
eq('a = b c\t# d # e\n', {'a': 'b c'}, 3)
eq('a = "  x # y  "\n', {'a': '  x # y  '}, 4)
eq('a = "q\\"r\\\\s\\nt"   # fine\n', {'a': 'q"r\\s\nt'}, 4)
bad('a = "x" y\n', 1)
bad('ok = 1\na = "open\n', 2)
eq('t = true\nf = false\nn = 12\nm = -3\ns = 1.5\nu = True\n', {'t': True, 'f': False, 'n': 12, 'm': -3, 's': '1.5', 'u': 'True'}, 5)
eq('a = "12"\nb = "true"\n', {'a': '12', 'b': 'true'}, 5)
eq('name =\nother =   # nothing\n', {'name': '', 'other': ''}, 6)
eq('a = 1\n[ web ]\na = 2\nhost = x\n[db]\nhost = y\n', {'a': 1, 'web.a': 2, 'web.host': 'x', 'db.host': 'y'}, 7)
bad('[we b]\n', 1)
bad('a b = 1\n', 1)
bad(' = 1\n', 1)
eq('a-b_9 = 1\n', {'a-b_9': 1}, 8)
bad('a = 1\nb = 2\na = 3\n', 3)
eq('a = 1\n[s]\na = 2\n', {'a': 1, 's.a': 2}, 9)
bad('[s]\na = 1\n[t]\nb = 1\n[s]\na = 2\n', 6)
bad('a = 1\njust words\n', 2)
eq('url = http://x/y?a=b\n', {'url': 'http://x/y?a=b'}, 1)
"""
r = subprocess.run([sys.executable, "-B", "-c", code], cwd=work, capture_output=True, text=True)
assert r.returncode == 0, (r.stderr.strip().splitlines() or ["failed"])[-1]
