from ..tax.rates import rate_for


def vat_for(category, net):
    return net * rate_for(category) // 100
