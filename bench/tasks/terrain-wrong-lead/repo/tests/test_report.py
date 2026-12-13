import sys, os
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from report import weekly


def test_midyear():
    assert weekly([("2023-06-14T12:00:00+00:00", 100), ("2023-06-15T12:00:00+00:00", 50)]) == {"2023-W24": 150}


if __name__ == "__main__":
    test_midyear()
    print("ok")
