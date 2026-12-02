import sys
sys.path.insert(0, sys.argv[1])
import cart
assert cart.total([50]) == 60.0
assert cart.total([100]) == 120.0
assert cart.total([200]) == 216.0
assert cart.total([60, 60]) == 129.6
assert cart.total([2000]) == 2160.0
