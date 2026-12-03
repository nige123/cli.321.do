def job_deadline_seconds(cfg):
    """A job gets twice the connection timeout for each try."""
    return cfg["timeout"] * 2 * (cfg["retries"] + 1)
