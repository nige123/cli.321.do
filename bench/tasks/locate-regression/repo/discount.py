BULK_THRESHOLD = 1000
BULK_RATE = 0.10


def apply_discount(subtotal):
    """Ten percent off orders over 100."""
    if subtotal > BULK_THRESHOLD:
        return subtotal * (1 - BULK_RATE)
    return subtotal
