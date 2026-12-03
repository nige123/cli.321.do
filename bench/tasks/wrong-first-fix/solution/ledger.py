"""The ledger.

A row is a sale or a refund: {"id", "kind", "customer", "month", "pence"}.
A sale may carry "adjustments", each {"pence": n} and sometimes
{"pence": n, "refund_id": id}.

A refund appears twice in the data: as a row of kind "refund" (negative
pence, in the month the money went back), and as an adjustment on the
sale it refunds, carrying that refund row's id. It is money moved once,
and it is counted where the refund row says: its month, its customer.

An adjustment with no refund_id (a discount) is money in its own right.
So is one whose refund_id names no row in the data: the row was lost,
and the adjustment is all there is.
"""


def entries(rows):
    """Every movement of money, once: (id, customer, month, pence)."""
    refunds = {r["id"] for r in rows if r.get("kind") == "refund"}
    out = []
    for r in rows:
        out.append((r["id"], r["customer"], r["month"], r["pence"]))
        for adj in r.get("adjustments", []):
            if adj.get("refund_id") in refunds:
                continue
            out.append((r["id"], r["customer"], r["month"], adj["pence"]))
    return out
