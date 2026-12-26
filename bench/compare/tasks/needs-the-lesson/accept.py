# Copyright Nige Ltd. Author: Nigel Hamilton.
# Is the work right?  The report ends with its total, the tax in.
import sys
lines = open(sys.argv[1] + '/report.txt').read().split('\n')
lines = [l for l in lines if l.strip()]
if lines[-1] != 'total 120':
    sys.stderr.write('the last line is %r, not the total with the tax in\n' % lines[-1])
    sys.exit(1)
