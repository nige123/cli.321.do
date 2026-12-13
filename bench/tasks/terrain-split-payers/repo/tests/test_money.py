import sys, os
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from money import to_pence, fmt


def test_to_pence():
    assert to_pence("12.34") == 1234
    assert to_pence("12") == 1200
    assert to_pence("0.5") == 50


def test_fmt():
    assert fmt(1234) == "£12.34"
    assert fmt(-5) == "-£0.05"


if __name__ == "__main__":
    test_to_pence()
    test_fmt()
    print("ok")
