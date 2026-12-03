"""Helpers for labels on screens. Not used for tax."""


def singularise(label):
    label = label.strip()
    return label[:-2] if label.endswith("es") else label.rstrip("s")


def shorten(label, n=12):
    return label if len(label) <= n else label[: n - 1] + "~"
