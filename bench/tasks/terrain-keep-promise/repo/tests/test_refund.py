import sys, os
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from refunds import refund


def test_one_of_two():
    assert refund(1000, 2, 1) == 500


if __name__ == "__main__":
    test_one_of_two()
    print("ok")
