from .pricing.totals import vat_for


def summarise(orders):
    """One row an order, with its VAT in pence."""
    return [{"category": o["category"], "net": o["net"], "vat": vat_for(o["category"], o["net"])} for o in orders]
