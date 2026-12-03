def connect_timeout_seconds(cfg):
    """How long a connection may take."""
    return cfg["timeout"]


def describe(cfg):
    return "%s: connects within %gs, %d retries" % (cfg["name"], cfg["timeout"], cfg["retries"])
