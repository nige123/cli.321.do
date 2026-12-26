# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::Learn::Terms;
use Do321::Learn::Place;
use Do321::Learn::Lesson;
use Do321::Learn::WorkAsked;
use Do321::Learn::Lessons;
use Do321::Learn::KnowledgeStore;
use Do321::Learn::Told;
use Do321::Learn::Guard;
use Do321::Learn::Applied;
use Do321::Learn::Work;

#| What `use Do321::Learn` gives: every name of what is learnt, each
#| from the module that owns it.
sub EXPORT {
    %(
        # Terms
        'SCHEMA-LESSON' => SCHEMA-LESSON, 'SCHEMA-OUTCOME' => SCHEMA-OUTCOME,
        'SCHEMA-VALUE' => SCHEMA-VALUE,   'OUTCOMES-A-PERSON-SAYS' => OUTCOMES-A-PERSON-SAYS,
        'CAUSES' => CAUSES,               'NOT-THE-AGENT' => NOT-THE-AGENT,
        'JUDGES' => JUDGES,               'LESSON-STATES' => LESSON-STATES,
        'LEFT-OUT-BECAUSE' => LEFT-OUT-BECAUSE,
        'MOST-FILES-A-LESSON-NAMES' => MOST-FILES-A-LESSON-NAMES,
        'MIN-SAMPLE' => MIN-SAMPLE,       'LESSONS-CAP' => LESSONS-CAP,
        'ISSUER-LOCAL' => ISSUER-LOCAL,   'LABEL-CONFIDENTIAL' => LABEL-CONFIDENTIAL,
        # Place
        '&place-of' => &place-of, '&place-name' => &place-name,
        # Lesson
        'Lesson' => Lesson,                       '&lesson-label' => &lesson-label,
        '&lesson-owner' => &lesson-owner,         '&lesson-expired' => &lesson-expired,
        '&lesson-applies' => &lesson-applies,     '&scope-text' => &scope-text,
        '&set-lesson-state' => &set-lesson-state, '&remove-lesson' => &remove-lesson,
        '&mark-in-skill' => &mark-in-skill,       '&rescope-lesson' => &rescope-lesson,
        '&restore-lesson' => &restore-lesson,
        # WorkAsked
        'WorkAsked' => WorkAsked, '&paths-named-in' => &paths-named-in,
        # Lessons
        'LessonFolder' => LessonFolder, '&lessons-dir' => &lessons-dir,
        '&lessons' => &lessons,         '&lesson' => &lesson,
        '&add-lesson' => &add-lesson,
        # KnowledgeStore
        'KnowledgeStore' => KnowledgeStore, '&knowledge-stores' => &knowledge-stores,
        '&store-serves' => &store-serves,   '&stores-providers' => &stores-providers,
        '&stores-for' => &stores-for,       '&lessons-in-reach' => &lessons-in-reach,
        '&lesson-access' => &lesson-access,
        # Told, Guard and Applied
        '&known-lines' => &known-lines,       '&private-in' => &private-in,
        'LessonsForWork' => LessonsForWork,   '&lines-as-they-stand' => &lines-as-they-stand,
        '&secret-in' => &secret-in,           '&applied-file' => &applied-file,
        '&record-applied' => &record-applied,
        # Work
        'Work' => Work,
    );
}

unit module Do321::Learn;

#| What 321 keeps so that work gets better and its value can be seen:
#| a repository's lessons, what came of a run, and the sums over them.
#|
#| Each is kept in a place of its own:
#|   a lesson    <repo>/.321/lessons/<id>.json   what work in that repository
#|                                               taught, kept in it for life
#|   applied     ~/.321/learn/applied.ndjson     where a run worked and what
#|                                               it was started knowing
#|   an outcome  ~/.321/learn/outcomes.ndjson    what a person or a work
#|                                               system said of a run
#| A lesson belongs to the scope it was learnt in, and is kept only where
#| that scope's owner keeps it.  The scope is the repository, or a
#| knowledge store its owner keeps for more than one (an organisation's,
#| a team's, a person's own) and names in policy with the places that may
#| draw on it.  A run is told the lessons of the repository it works in
#| and of the stores that name that repository, and no others.  Nothing
#| moves a lesson from one scope to another.  Every lesson is
#| confidential to its scope: what is made from it inherits that, until a
#| person who may says otherwise, by name.  A receipt
#| is never rewritten: what is learnt about a run afterwards sits beside
#| it.  Nothing here is an instruction with authority: a lesson reaches an
#| agent as what is already known, it grants nothing, and a run's grants
#| are the package's alone.
#|
#| This is the front.  Each idea has a module under Learn/: Terms (the
#| fixed words), Place (the repository work is done in), Lesson (one
#| lesson and its rules), Lessons (where a place keeps them),
#| KnowledgeStore (a scope wider than a repository), Told (what a run is
#| told), Guard (words that should not be written), Applied (what a run
#| was started knowing), Work (one run as the sums need it) and Files
#| (how all of it is read and written).
