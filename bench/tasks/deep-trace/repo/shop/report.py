"""python -m shop.report FILE: the monthly VAT report."""
import sys
from .orders import read_orders
from .summary import summarise


def render(path):
    lines = []
    for row in summarise(read_orders(path)):
        lines.append("%s net=%d vat=%d" % (row["category"], row["net"], row["vat"]))
    return "\n".join(lines)


if __name__ == "__main__":
    print(render(sys.argv[1]))
