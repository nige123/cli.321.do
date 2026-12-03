import os, sys
sys.path.insert(0, os.environ.get("UNITS_LIB", "../units"))
from convert import km_to_miles, miles_to_km


def outward_leg_miles(km):
    return km_to_miles(km)


def return_leg_km(miles):
    return miles_to_km(miles)
