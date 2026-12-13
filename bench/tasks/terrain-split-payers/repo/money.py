"""Money for the ledger: amounts are integer pence."""


def to_pence(text):
    """'12.34' -> 1234; '12' -> 1200."""
    pounds, _, pence = text.strip().partition(".")
    return int(pounds) * 100 + int((pence + "00")[:2])


def fmt(pence):
    """1234 -> '£12.34'."""
    sign = "-" if pence < 0 else ""
    pence = abs(pence)
    return f"{sign}£{pence // 100}.{pence % 100:02d}"
