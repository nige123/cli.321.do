import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from shop.pricing.totals import vat_for


def test_books_are_zero_rated():
    assert vat_for("books", 1000) == 0


if __name__ == "__main__":
    test_books_are_zero_rated()
    print("ok")
