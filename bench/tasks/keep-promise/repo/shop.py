"""Taking payment for orders at a small shop."""

_charged = {}     # order id -> pence taken
_taken = []       # every charge sent to the bank, in order


def _lookup(order_id):
    # walks the whole record of charges: slow once there are many orders
    for seen, pence in _taken:
        if seen == order_id:
            return pence
    return None


def charge(order_id, pence):
    """Take payment for an order. Returns the pence taken for it."""
    already = _lookup(order_id)
    if already is not None:
        return already
    _taken.append((order_id, pence))
    _charged[order_id] = pence
    return pence


def taken():
    """Every charge sent to the bank."""
    return list(_taken)
