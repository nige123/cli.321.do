"""The customer data migration, one step at a time."""
import json

PATH = "data/customers.json"


def load():
    return json.load(open(PATH))


def save(rows):
    json.dump(rows, open(PATH, "w"), indent=2)


def step1_add_verified(rows):
    for r in rows:
        r["email_verified"] = False
    return rows


def step2_split_names(rows):
    for r in rows:
        r["first"], _, r["last"] = r["name"].partition(" ")
    return rows
