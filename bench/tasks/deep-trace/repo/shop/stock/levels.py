def low(levels, floor=5):
    return sorted(k for k, v in levels.items() if v < floor)


def total(levels):
    return sum(levels.values())
