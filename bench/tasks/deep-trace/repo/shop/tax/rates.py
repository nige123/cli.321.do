from .tables import RATES, DEFAULT_RATE
from ..util.text import singular


def rate_for(category):
    return RATES.get(singular(category), DEFAULT_RATE)
