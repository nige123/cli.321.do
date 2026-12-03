"""Breakage allowances for glass. Nothing to do with tax."""
BREAKAGE_PERCENT = 3


def allowance(units):
    return units * BREAKAGE_PERCENT // 100
