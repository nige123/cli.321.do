import sys
sys.path.insert(0, sys.argv[1])
import calc
assert calc.add(2, 3) == 5 and calc.add(-1, 1) == 0 and calc.add(10, -4) == 6
assert calc.double(7) == 14
