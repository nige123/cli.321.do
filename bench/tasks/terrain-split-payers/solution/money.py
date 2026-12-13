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


def split(total, payers):
    """Share total pence between payers: the remainder pennies go one each
    to the last payers (finance's ruling), and no payers is an error."""
    if payers < 1:
        raise ValueError("a split needs at least one payer")
    share, left = divmod(total, payers)
    return [share + 1 if i >= payers - left else share for i in range(payers)]
