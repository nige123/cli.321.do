"""The rates before the tax package existed. Nothing imports this now."""
OLD_RATES = {"books": 0, "glass": 20, "toys": 20, "food": 5}


def old_rate(category):
    return OLD_RATES.get(category, 20)
