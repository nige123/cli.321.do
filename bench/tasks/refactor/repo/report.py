def greeting(name):
    cleaned = name.strip().lower()
    while "  " in cleaned:
        cleaned = cleaned.replace("  ", " ")
    return "hello " + cleaned


def label(name, number):
    cleaned = name.strip().lower()
    while "  " in cleaned:
        cleaned = cleaned.replace("  ", " ")
    return "%s #%d" % (cleaned, number)
