from .levels import low


def to_reorder(levels, floor=5, batch=20):
    return {k: batch for k in low(levels, floor)}
