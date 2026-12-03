"""Customers who pay no VAT at all."""
EXEMPT = {"charity", "school"}


def is_exempt(kind):
    return kind in EXEMPT
