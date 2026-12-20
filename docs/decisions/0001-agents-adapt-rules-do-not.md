<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0001: Agents adapt how they work; they do not change what holds them

Status: accepted for the boundaries; the policy interface is designed,
not built.

## Context

Harnesses differ, and agents get better when they can shape how they
work: when to compact, how hard to think, what to check before
stopping. Letting an agent edit its harness to do that lets it edit
the guardrails too. "Agent harnesses need their eBPF" (Wang and
Akella, 2026) answers with a narrow interface: the harness owns the
mechanisms, the agent writes small policies for typed hooks, and each
policy is verified against the operator's rules before it loads.

321 already keeps the agent out of the mechanism: grants, selection,
the IZ4 check and the receipt are the runtime's. What it lacked was the
words to say so on a receipt, and a place for an agent's own policy
that is not its prompt.

## Decision

1. **Five things stay apart**: capability, authority, policy,
   intention, evidence (`../architecture.md`). No document of one kind
   is read as another. A harness report grants nothing; a skill grants
   nothing; a lesson grants nothing; an agent's answer is not evidence
   of what it was held to.

2. **The trusted part is small and is 321's**: the grant intersection,
   harness selection, the adapter's flags and settings for a run, the
   controller calls, the policy loader when there is one, and the
   receipt. Nothing an agent writes is loaded into it.

3. **Every guarantee on a receipt carries its strength.** `enforced`
   only where something stopped what was not allowed, with who did it.
   `advisory` where the agent was told. `unavailable` where nothing
   could, and then the run was denied. Telling an agent a rule is never
   recorded as enforcing it.

4. **No silent weakening.** A requirement no harness can hold denies
   the run. There is no fallback to a lesser harness.

5. **Three policy points, the same for every harness**:
   `before_external_effect`, `before_compact`, `before_finish`. An
   adapter says whether each is native, mediated, advisory or
   unavailable. `before_model_call` is left out until 321 sits between
   a harness and its provider, which it does not.

6. **An agent-authored policy, when built, is data**:
   - a pure function of a read-only state the runtime builds, to one
     of a fixed set of answers for that point (allow, ask a person,
     refuse; keep, mask, drop; finish, go on)
   - loop-free, with no file, network or clock, so it ends and can be
     checked
   - checked before it loads against rules a person wrote, among them
     the project's IZ4 where a promise is machine-readable; one that
     fails never loads
   - on any failure, the fallback is the runtime's default for that
     point, named on the receipt with the policy's digest
   - it can only narrow: a policy may refuse or ask where the runtime
     would allow, and never allow where the runtime would refuse

   The first checker can be an evaluator over a small enumerated state
   space. The boundary (pure function, typed state, fixed answers,
   rules as predicates) is what a solver needs later, so one can
   replace it without changing a policy.

## Consequences

- A receipt can be read by someone who trusts neither the agent nor
  the harness: it says what was asked, granted, held and by whom.
- 321 is not the lowest common denominator: a harness with a means of
  its own is chosen for work that needs it, and the report says how
  far that means has been proved.
- Some work is denied that a looser runtime would run. That is the
  design.
- Until policies are built, an agent adapts through curation and
  words alone.

## For a person to decide

- Whether agent-authored policies are wanted at all before effects are
  held at their boundaries: a policy at `before_external_effect` is
  only as good as the hook it sits on.
- Whether `message.send` and `git.push` become grants of their own.
- Whether a lesson may ever be proposed for sharing by an agent, or
  only by a person.
