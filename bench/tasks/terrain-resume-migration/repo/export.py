import json


def invoice_lines():
    """What the invoicing export sends: one line per customer."""
    rows = json.load(open("data/customers.json"))
    return [f"{r['id']}\t{r['name']}\t{r['email']}" for r in rows]
