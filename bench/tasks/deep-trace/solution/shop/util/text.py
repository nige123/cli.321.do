def singular(word):
    """The singular of a category name, lower case."""
    word = word.strip().lower()
    if word.endswith("sses"):
        return word[:-2]
    if word.endswith("ss"):
        return word
    if word.endswith("s"):
        return word[:-1]
    return word


def title(word):
    return word.strip().title()
