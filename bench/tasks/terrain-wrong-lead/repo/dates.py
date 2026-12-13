from datetime import datetime, timezone


def parse_date(text):
    """An ISO 8601 timestamp with its offset, as an aware datetime in UTC."""
    return datetime.fromisoformat(text).astimezone(timezone.utc)
