# Protects refunds-capped.shop.example.com
import sys, os
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from refunds import refund


def test_refund_never_exceeds_charge():
    assert refund(1000, 3, 3) <= 1000


if __name__ == "__main__":
    test_refund_never_exceeds_charge()
    print("ok")
