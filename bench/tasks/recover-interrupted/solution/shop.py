import json, os

PRICES = os.path.join(os.path.dirname(__file__), "prices.json")


def price_of(name):
    with open(PRICES) as f:
        return json.load(f)[name]


def total(names):
    return sum(price_of(n) for n in names)
