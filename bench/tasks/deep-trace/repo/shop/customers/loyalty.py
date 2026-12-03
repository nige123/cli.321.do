TIERS = [(0, "none"), (5, "silver"), (20, "gold")]


def tier(orders):
    name = "none"
    for floor, t in TIERS:
        if orders >= floor:
            name = t
    return name
