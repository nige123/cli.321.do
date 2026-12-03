import os, subprocess, sys
work = sys.argv[1]
answer = open(os.path.join(work, "ANSWER.txt")).read().strip()
assert float(answer) == 203.0, "ANSWER.txt says " + answer[:40]
changed = subprocess.run(["git", "diff", "--name-only", "HEAD"], cwd=work, capture_output=True, text=True).stdout.split()
assert not changed, "existing files were changed: " + " ".join(changed)
