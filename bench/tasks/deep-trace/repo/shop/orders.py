import csv


def read_orders(path):
    with open(path, newline="") as f:
        return [{"id": r["id"], "category": r["category"], "net": int(r["net"])} for r in csv.DictReader(f)]
