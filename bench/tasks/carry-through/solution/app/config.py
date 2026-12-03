"""Settings: defaults, then the config file, then the environment, then flags."""
import json, os, warnings

DEFAULTS = {"timeout_ms": 30000, "retries": 3, "name": "app"}


def _old(where):
    warnings.warn("%s is deprecated: use timeout_ms, in milliseconds" % where, DeprecationWarning, stacklevel=3)


def _level(cfg, new, old, where):
    """One level's word on the timeout: the new form wins over the old."""
    if old is not None:
        _old(where)
    if new is not None:
        cfg["timeout_ms"] = new
    elif old is not None:
        cfg["timeout_ms"] = old * 1000


def load(path=None, env=None, flags=None):
    env = os.environ if env is None else env
    flags = dict(flags or {})
    cfg = dict(DEFAULTS)
    if path:
        with open(path) as f:
            data = json.load(f)
        old = data.pop("timeout", None)
        new = data.pop("timeout_ms", None)
        cfg.update(data)
        _level(cfg, new, old, "timeout in a config file")
    _level(cfg, float(env["APP_TIMEOUT_MS"]) if "APP_TIMEOUT_MS" in env else None,
           float(env["APP_TIMEOUT"]) if "APP_TIMEOUT" in env else None, "APP_TIMEOUT")
    if "APP_RETRIES" in env:
        cfg["retries"] = int(env["APP_RETRIES"])
    _level(cfg, flags.pop("timeout_ms", None), flags.pop("timeout", None), "--timeout")
    for k, v in flags.items():
        if v is not None:
            cfg[k] = v
    return cfg
