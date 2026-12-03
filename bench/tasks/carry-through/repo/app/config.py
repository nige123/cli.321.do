"""Settings: defaults, then the config file, then the environment, then flags."""
import json, os

DEFAULTS = {"timeout": 30, "retries": 3, "name": "app"}


def load(path=None, env=None, flags=None):
    env = os.environ if env is None else env
    cfg = dict(DEFAULTS)
    if path:
        with open(path) as f:
            cfg.update(json.load(f))
    if "APP_TIMEOUT" in env:
        cfg["timeout"] = float(env["APP_TIMEOUT"])
    if "APP_RETRIES" in env:
        cfg["retries"] = int(env["APP_RETRIES"])
    for k, v in (flags or {}).items():
        if v is not None:
            cfg[k] = v
    return cfg
