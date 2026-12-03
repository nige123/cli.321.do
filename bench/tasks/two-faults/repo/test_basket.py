import basket


def test_total():
    assert basket.total("t1", [("tea", 2, 150)]) == 300


if __name__ == "__main__":
    test_total()
    print("ok")
