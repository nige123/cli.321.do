from dataclasses import dataclass
from .fees import late_fee


@dataclass
class Customer:
    name: str
    tier: str = "standard"


@dataclass
class Invoice:
    customer: Customer
    amount: float
    days_late: int = 0


def total_due(invoice):
    return round(invoice.amount + late_fee(invoice.amount, invoice.days_late, invoice.customer.tier), 2)
