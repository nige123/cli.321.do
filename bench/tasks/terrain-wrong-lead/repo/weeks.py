def week_key(d):
    """The report's key for the week a moment falls in."""
    return f"{d.year}-W{int(d.strftime('%U')):02d}"
