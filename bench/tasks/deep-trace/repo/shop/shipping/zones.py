ZONES = {"uk": 0, "eu": 1, "world": 2}


def zone_of(country):
    return ZONES.get(country.lower(), 2)
