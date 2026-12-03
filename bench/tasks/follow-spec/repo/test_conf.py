from conf import parse


def test_simple():
    assert parse("name = tea\nsize = large\n") == {"name": "tea", "size": "large"}


if __name__ == "__main__":
    test_simple()
    print("ok")
