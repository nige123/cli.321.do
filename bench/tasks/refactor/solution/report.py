def clean_name(name):
    cleaned = name.strip().lower()
    while "  " in cleaned:
        cleaned = cleaned.replace("  ", " ")
    return cleaned


def greeting(name):
    return "hello " + clean_name(name)


def label(name, number):
    return "%s #%d" % (clean_name(name), number)
