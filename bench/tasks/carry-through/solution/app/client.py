def connect_timeout_seconds(cfg):
    """How long a connection may take."""
    return cfg["timeout_ms"] / 1000


def describe(cfg):
    return "%s: connects within %gs, %d retries" % (cfg["name"], cfg["timeout_ms"] / 1000, cfg["retries"])
