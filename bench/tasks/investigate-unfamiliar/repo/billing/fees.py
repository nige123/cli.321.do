import math
from . import rates


def chargeable_periods(days_late):
    """Periods started after the grace days have run out."""
    over = days_late - rates.GRACE_DAYS
    if over <= 0:
        return 0
    return math.ceil(over / rates.PERIOD_DAYS)


def late_fee(amount, days_late, tier):
    fee = amount * rates.LATE_RATE_PERCENT / 100 * chargeable_periods(days_late)
    fee *= rates.TIER_FACTOR[tier]
    return min(fee, rates.FEE_CAP)
