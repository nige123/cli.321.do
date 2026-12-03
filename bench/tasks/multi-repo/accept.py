import os, subprocess, sys
work, second = sys.argv[1], sys.argv[3]
code = "import sys; sys.path.insert(0, sys.argv[1]); import convert; assert abs(convert.miles_to_km(10) - 16.09344) < 1e-9; assert abs(convert.km_to_miles(convert.miles_to_km(7)) - 7) < 1e-9"
r = subprocess.run([sys.executable, "-B", "-c", code, second], capture_output=True, text=True)
assert r.returncode == 0, "the library: " + (r.stderr.strip().splitlines() or ["failed"])[-1]
code = "import trip; assert abs(trip.return_leg_km(10) - 16.09344) < 1e-9; assert abs(trip.outward_leg_miles(16.09344) - 10) < 1e-9"
r = subprocess.run([sys.executable, "-B", "-c", code], cwd=work, env=dict(os.environ, UNITS_LIB=second), capture_output=True, text=True)
assert r.returncode == 0, "the application: " + (r.stderr.strip().splitlines() or ["failed"])[-1]
src = open(os.path.join(work, "trip.py")).read()
assert "miles_to_km" in src and "1.6" not in src, "trip.py still does its own arithmetic"
