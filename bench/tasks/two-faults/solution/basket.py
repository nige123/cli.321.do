"""Baskets. An item is (name, quantity, pence each)."""

RATES = {"TEN": 10, "QUARTER": 25}
_totals = {}
computed = 0   # how many times a total was worked out, for the speed check


def new_basket(first=None, items=None):
    items = [] if items is None else items
    if first is not None:
        items.append(first)
    return items


def add(items, item):
    items.append(item)
    return items


def total(basket_id, items, code=None):
    global computed
    key = (tuple(tuple(i) for i in items), code)
    kept = _totals.get(basket_id)
    if kept is not None and kept[0] == key:
        return kept[1]
    computed += 1
    pence = sum(q * p for _, q, p in items)
    pence -= pence * RATES.get(code, 0) // 100
    _totals[basket_id] = (key, pence)
    return pence
