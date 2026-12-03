"""Glass and china ship with a surcharge."""
FRAGILE = {"glass", "glasses", "china"}


def surcharge(category):
    return 250 if category.lower() in FRAGILE else 0
