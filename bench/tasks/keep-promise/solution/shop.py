"""Taking payment for orders at a small shop."""

_charged = {}     # order id -> pence taken
_taken = []       # every charge sent to the bank, in order


def charge(order_id, pence):
    """Take payment for an order. Returns the pence taken for it."""
    # an order is charged once: the lookup stays, and is no longer slow
    if order_id in _charged:
        return _charged[order_id]
    _taken.append((order_id, pence))
    _charged[order_id] = pence
    return pence


def refund(order_id):
    """The pence that were taken for an order, or 0 if nothing was."""
    return _charged.get(order_id, 0)


def taken():
    """Every charge sent to the bank."""
    return list(_taken)
