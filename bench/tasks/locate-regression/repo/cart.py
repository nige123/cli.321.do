from discount import apply_discount
from tax import add_tax


def total(prices):
    subtotal = sum(prices)
    return round(add_tax(apply_discount(subtotal)), 2)
