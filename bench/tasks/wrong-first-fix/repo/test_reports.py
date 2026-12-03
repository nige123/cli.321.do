from reports import total

ROWS = [
    {"id": "s1", "kind": "sale", "customer": "ann", "month": "2026-01", "pence": 3000,
     "adjustments": [{"pence": -500, "refund_id": "r1"}]},
    {"id": "r1", "kind": "refund", "customer": "ann", "month": "2026-02", "pence": -500},
]


def test_total():
    assert total(ROWS) == 2500


if __name__ == "__main__":
    test_total()
    print("ok")
