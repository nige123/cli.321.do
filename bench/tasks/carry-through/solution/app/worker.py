def job_deadline_seconds(cfg):
    """A job gets twice the connection timeout for each try."""
    return cfg["timeout_ms"] / 1000 * 2 * (cfg["retries"] + 1)
