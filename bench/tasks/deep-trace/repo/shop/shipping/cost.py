from .zones import zone_of

BASE = [300, 900, 1800]


def cost(country, kilos):
    return BASE[zone_of(country)] + 50 * max(0, kilos - 1)
