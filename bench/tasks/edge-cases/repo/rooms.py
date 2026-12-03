def free_slots(bookings, day_start, day_end, min_minutes):
    """The free gaps in a room's day.

    bookings is a list of (start, end) pairs in minutes since midnight,
    in any order. Bookings may overlap or touch each other, and may lie
    partly or wholly outside the day. A booking whose end is not after
    its start takes up no time and is ignored.

    Return the gaps between day_start and day_end in which nothing is
    booked, as a list of (start, end) tuples in order of time. A gap
    shorter than min_minutes is left out; one of exactly min_minutes is
    kept. Two bookings that touch leave no gap between them. If
    day_end is not after day_start there are no gaps. bookings is not
    changed.
    """
    raise NotImplementedError
