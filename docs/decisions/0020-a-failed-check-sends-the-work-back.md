<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0020: A failed check sends the work back before a person is asked

2026-12-23. Asked for by the owner: 321 should try to resolve the work
package itself.

## What was wrong

A package can bind checks to its work, which 321 runs itself once the
agent has stopped. When one failed, the run ended blocked. The agent was
never told. A person, or the work system that issued the package, had to
read the receipt, see that a test failed, and send the same work back by
hand. That is a demand on a person's attention for something the run
already had the authority, the budget and the evidence to mend.

## What was decided

1. **The agent hears of it first.** When the agent says the work is done
   and a check that decides a condition fails, the run makes another
   attempt. The agent is told which check did not pass, what 321 saw and
   the last of what the check printed.
2. **Inside what the run already has.** The attempt spends from the same
   budget, on the same harness, under the same grants. Nothing in the
   package changes and nothing is granted. With the budget spent, the
   work does not go back.
3. **Twice at most** (`MOST-TIMES-SENT-BACK`). An agent that cannot mend
   it in two goes is not going to, and the person should see it.
4. **Some failures are a person's.** A check marked `observe` decides
   nothing, so it sends nothing back. A pinned file that changed is the
   agent rewriting what judges it, and a check that could not run is the
   machine's fault, not the work's. Those end the run as before.
5. **The agent is told what it could have seen itself.** A check runs
   only where the run holds `shell.run`, confined more tightly than the
   run. Its output is nothing the agent could not have printed, so
   telling it widens nothing.

## What it leaves

- The receipt's `checks` is what each check came to as the work was
  left. That one failed earlier is in the attempts, the instruction
  history and a `progress` event, not in a field of its own.
- An unmet done condition with no check is still the agent's word, and
  still goes on only where the agent's own plan says to climb for it.
- Whether going back helps is not measured. `321 value` counts attempts;
  nothing yet compares runs that went back with runs that did not.
