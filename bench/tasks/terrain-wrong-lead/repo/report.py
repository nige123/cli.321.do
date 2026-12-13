from dates import parse_date
from weeks import week_key


def weekly(rows):
    """rows: [(iso timestamp, pence)] -> {week key: pence}."""
    out = {}
    for stamp, pence in rows:
        k = week_key(parse_date(stamp))
        out[k] = out.get(k, 0) + pence
    return out
