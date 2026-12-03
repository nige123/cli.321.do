import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from app import config


def test_defaults():
    assert config.load(env={})["retries"] == 3


if __name__ == "__main__":
    test_defaults()
    print("ok")
