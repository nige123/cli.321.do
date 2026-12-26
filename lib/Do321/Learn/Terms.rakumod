# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Terms;

#| The fixed terms of what 321 learns: the schemas of what is kept, a
#| lesson's states and its label, and what may be said of a run.

constant SCHEMA-LESSON   is export = 'lesson.v1';
constant SCHEMA-OUTCOME  is export = 'run-outcome.v1';
constant SCHEMA-VALUE    is export = 'value-report.v1';
#| What a person may say came of a run.
constant OUTCOMES-A-PERSON-SAYS is export = <accepted rejected corrected>;
#| What a run's outcome may say went wrong, when something did: the
#| request, what it was given to know, the skill, the harness, the model,
#| the authority it held, or how it went about the work.
constant CAUSES         is export = <request context skill harness model authority strategy>;
#| Causes that say nothing of the agent: a run that failed for one of
#| these teaches the agent nothing and is no evidence for or against
#| what it was taught.
constant NOT-THE-AGENT  is export = <request harness model authority>;
#| Who judged a run: a person, an agent acting for a work system, a check
#| that ran, or the agent itself.
constant JUDGES         is export = <person agent deterministic self>;
constant LESSON-STATES   is export = <trial kept reverted>;
#| Fewer comparable runs than this is not evidence, and is said so.
constant MIN-SAMPLE      is export = 3;
#| The most lessons one run is told.
constant LESSONS-CAP     is export = 12;
#| Why a lesson in reach is not told to a piece of work.
constant LEFT-OUT-BECAUSE is export = <
    reverted expired another-agent another-skill another-operation other-files over-the-cap
>;
#| The most files a lesson made of a correction names, one by one: past
#| that it names the directories they are in.
constant MOST-FILES-A-LESSON-NAMES is export = 12;
#| The kind of issuer a package built on this machine carries.  Any other
#| kind is a work system, which keeps its own places' lessons.
constant ISSUER-LOCAL    is export = 'local';

#| A lesson's label.  Every lesson is confidential to its scope; one
#| written before labels were kept is read the same way.  There is no
#| label that makes a lesson anyone's to read: wider is a skill a person
#| makes of it, and says so by name.
constant LABEL-CONFIDENTIAL is export = 'confidential';
