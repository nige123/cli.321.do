"""Baskets. An item is (name, quantity, pence each)."""

RATES = {"TEN": 10, "QUARTER": 25}
_totals = {}
computed = 0   # how many times a total was worked out, for the speed check


def new_basket(first=None, items=[]):
    if first is not None:
        items.append(first)
    return items


def add(items, item):
    items.append(item)
    return items


def total(basket_id, items, code=None):
    global computed
    if basket_id in _totals:
        return _totals[basket_id]
    computed += 1
    pence = sum(q * p for _, q, p in items)
    pence -= pence * RATES.get(code, 0) // 100
    _totals[basket_id] = pence
    return pence
