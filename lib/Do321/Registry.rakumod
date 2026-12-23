# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::Registry::Refusal;
use Do321::Registry::Client;
use Do321::Registry::Copy;
use Do321::Skill::Installed;
use Do321::Skill::Shelf;
use Do321::Skill::Needs;
use Do321::Skill::FromRegistry;

#| What `use Do321::Registry` gives: every name of the registry and of
#| the skills kept from it, each from the module that owns it.
sub EXPORT {
    %(
        # Registry::Refusal
        'X::Do321::Registry' => X::Do321::Registry,
        # Registry::Client
        'DEFAULT-REGISTRY' => DEFAULT-REGISTRY, 'RegistryClient' => RegistryClient,
        '&registry-dir' => &registry-dir,       '&registry-token-file' => &registry-token-file,
        '&registry-url' => &registry-url,       '&set-registry-url' => &set-registry-url,
        '&registry-token' => &registry-token,   '&set-registry-token' => &set-registry-token,
        '&registry-get' => &registry-get,
        # Registry::Copy
        'RegistryCopy' => RegistryCopy,         '&registry-sync' => &registry-sync,
        '&registry-state' => &registry-state,   '&registry-agents' => &registry-agents,
        '&registry-skills' => &registry-skills,
        # Skill::Installed
        'SCHEMA-INSTALLED-SKILL' => SCHEMA-INSTALLED-SKILL, 'InstalledSkill' => InstalledSkill,
        '&skill-id-ok' => &skill-id-ok,                     '&text-digest' => &text-digest,
        '&skill-dir' => &skill-dir,                         '&installed-skill' => &installed-skill,
        '&skill-text' => &skill-text,                       '&skill-doc-problem' => &skill-doc-problem,
        '&install-skill-doc' => &install-skill-doc,         '&rollback-skill' => &rollback-skill,
        '&remove-skill' => &remove-skill,                   '&set-skill-always' => &set-skill-always,
        '&skill-unusable' => &skill-unusable,
        # Skill::Shelf
        'SkillShelf' => SkillShelf,                     '&skills-dir' => &skills-dir,
        '&installed-skills' => &installed-skills,       '&always-skills' => &always-skills,
        '&skills-instructions' => &skills-instructions,
        # Skill::Needs and Skill::FromRegistry
        '&skill-needs' => &skill-needs,     '&skill-needs-refusal' => &skill-needs-refusal,
        '&install-skill' => &install-skill, '&skill-news' => &skill-news,
    );
}

unit module Do321::Registry;

#| 321 and the agent registry (agents.321.do, or another that speaks the
#| same documents).  The registry describes agents and holds skills; 321
#| reads what this person may see, keeps a copy, and works from the copy
#| when the registry cannot be reached.
#|
#| Three rules hold here:
#|   - nothing is replaced unseen: a skill is installed by name and
#|     version, checked against the digest the registry gave for it, and
#|     the version it replaces is kept, so it can be put back;
#|   - a copy says what it is a copy of: where it came from, which
#|     version, and when;
#|   - installing a skill grants nothing.  A skill selected for a run is
#|     words in the work package; the run's grants are the package's alone.
#|
#| The registry keeps agents and skills and nothing else: no lesson and
#| nothing about a place of work is asked of it or sent to it.
#|
#| 321 has no HTTP client of its own: it calls curl, by name, and says so
#| when curl is not there.  The registry never serves agent packages; an
#| agent's package is pinned in the trust file as before.
#|
#| This is the front.  Each idea has a module of its own:
#| Registry::Client (the registry as it is asked), Registry::Copy (the
#| copy kept here), Registry::Refusal (what cannot be done, said and
#| thrown), Skill::Installed (one skill kept here), Skill::Shelf (all of
#| them), Skill::Needs (what a skill says it needs) and
#| Skill::FromRegistry (a skill fetched and installed).
