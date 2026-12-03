from ledger import entries


def total(rows):
    return sum(p for _, _, _, p in entries(rows))


def by_month(rows):
    out = {}
    for _, _, month, p in entries(rows):
        out[month] = out.get(month, 0) + p
    return out


def by_customer(rows):
    out = {}
    for _, customer, _, p in entries(rows):
        out[customer] = out.get(customer, 0) + p
    return out


def biggest_month(rows):
    months = by_month(rows)
    return max(sorted(months), key=lambda m: months[m]) if months else None
