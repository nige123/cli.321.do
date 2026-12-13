def refund(charge, lines, returned):
    """Refund for the returned lines of an order charged `charge` pence
    across `lines` equal lines: never more than was charged, and all of it
    when every line comes back."""
    if returned >= lines:
        return charge
    return charge * returned // lines
