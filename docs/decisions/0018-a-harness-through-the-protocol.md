<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0018: A harness through the protocol is its ideas, a module each

2026-12-23. Decided by the owner.

## What was wrong

`lib/Do321/Harness/ACP.rakumod` was the largest module in the library:
891 lines holding seven ideas. To change how Copilot CLI is held to its
grants, a person scrolled past the protocol's conversation and two other
vendors' configuration.

## What was decided

1. **A module for each idea**, under `ACP/`: `Grants` (which grants
   cover a kind of tool), `Talk` (one conversation, as messages in and
   out, with no process), `Harness` (one harness driven through the
   protocol), `Gemini`, `OpenCode` and `Copilot` (how each agent is held
   to its grants by its own configuration), and `Harnesses` (the three
   as 321 drives them).
2. **A vendor is one file.** What a vendor's tools are called, what
   holds it, and what it reaches are together, and nothing else is.
3. **The text moved as it was.** No routine was rewritten in this
   change: every line of the module is in one of its parts, and the
   parts add only their headings.
4. **`ACP.rakumod` is the front**: it says what the protocol enforces
   and how, and gives every name, so no caller and no test changed.

## What it does not change

Anything a harness is told or held to. Every name the module gives was
called before and after (the tool tables, what each vendor's hold writes
for a set of grants, a model's name, the three harnesses as they
describe themselves, and a conversation from its opening to the end of a
turn with a permission refused): the same 22 lines.

## What was left, and why

- **The four adapters keep their own `run`.** Claude Code, Codex, ACP
  and a command each start a process, listen, wait and say how it
  ended, and each already reads as those steps by name. One shared
  `run` in the `Adapter` role would join code paths that differ where
  it matters (what is listened to, and how each is asked to stop) for
  little gain in reading.
- **`ACPTalk` keeps its twenty attributes.** They are a connection, a
  turn and the tools seen, and could be three objects. The conversation
  is the part of the protocol 321 checks grants in, so it is left until
  it next has to change.
- **`ProcedureAdapter` is still one class of 690 lines.** Its tool call
  and its deploy boundary each pass the same five things between a
  dozen private methods, which is an object waiting to be named. That is
  the boundary approvals are enforced at; it is a change of its own.
