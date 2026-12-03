"""Shared costs. Amounts are whole pence."""


def owed(total_pence, paid_pence):
    return total_pence - paid_pence


def split(total_pence, ways):
    base, extra = divmod(total_pence, ways)
    return [base] * (ways - extra) + [base + 1] * extra
