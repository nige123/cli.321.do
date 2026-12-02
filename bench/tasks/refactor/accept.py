import os, sys
sys.path.insert(0, sys.argv[1])
import report
assert report.greeting("  Ada   Lovelace ") == "hello ada lovelace"
assert report.label(" GRACE  Hopper", 7) == "grace hopper #7"
assert report.clean_name("  A   B ") == "a b"
source = open(os.path.join(sys.argv[1], "report.py")).read()
assert source.count(".strip()") == 1, "the cleaning is still written more than once"
