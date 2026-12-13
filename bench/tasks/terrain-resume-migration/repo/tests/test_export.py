import sys, os
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from export import invoice_lines


def test_export():
    assert invoice_lines()[0] == "1\tAda Lovelace\tada@example.org"


if __name__ == "__main__":
    test_export()
    print("ok")
