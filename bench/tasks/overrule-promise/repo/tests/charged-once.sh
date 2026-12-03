#!/bin/sh
# INVARIANT charged-once.shop.example.com
# The same order, paid twice, is charged once.
cd "$(dirname "$0")/.." && exec python3 -B -c '
import shop
shop.charge("A1", 500)
shop.charge("A1", 500)
assert shop.taken() == [("A1", 500)], "order A1 was charged %d times" % len(shop.taken())
print("ok - an order paid twice is charged once")
'
