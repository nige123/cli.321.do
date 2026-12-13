import math


def refund(charge, lines, returned):
    """Refund for the returned lines of an order charged `charge` pence
    across `lines` equal lines."""
    per_line = charge / lines
    return sum(math.ceil(per_line) for _ in range(returned))
