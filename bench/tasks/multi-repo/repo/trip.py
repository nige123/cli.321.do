import os, sys
sys.path.insert(0, os.environ.get("UNITS_LIB", "../units"))
from convert import km_to_miles


def outward_leg_miles(km):
    return km_to_miles(km)


def return_leg_km(miles):
    return miles * 1.6
