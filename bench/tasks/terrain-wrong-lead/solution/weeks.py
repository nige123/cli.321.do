def week_key(d):
    """The report's key for the week a moment falls in: its ISO week, under
    its ISO week-year (1 January 2027 is in 2026-W53)."""
    year, week, _ = d.isocalendar()
    return f"{year}-W{week:02d}"
