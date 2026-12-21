# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn;

use Do321::JSON;
use Do321::Run::Dir;
use Do321::Learn::Words;
use Do321::Clock;
use Do321::Words;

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
#| The kind of issuer a package built on this machine carries.  Any other
#| kind is a work system, which keeps its own places' lessons.
constant ISSUER-LOCAL    is export = 'local';

sub read-doc(IO::Path $f) is export(:parts) {
    return Nil unless $f.e;
    my $d = try parse-json($f.slurp);
    $d ~~ Associative ?? $d !! Nil;
}

sub write-doc(IO::Path $f, %doc) is export(:parts) {
    $f.parent.mkdir unless $f.parent.d;
    write-atomic($f, encode-json(%doc) ~ "\n");
}

sub append-line(IO::Path $f, %doc) is export(:parts) {
    $f.parent.mkdir unless $f.parent.d;
    my $h = $f.open(:a);
    $h.say(encode-json(%doc));
    $h.close;
}

sub read-lines(IO::Path $f --> List) is export(:parts) {
    return () unless $f.e;
    $f.lines.map({ try parse-json($_) }).grep(Associative).List;
}

# ------------------------------------------------------------------- places

my sub git-says(Str $dir, *@ask --> Str) {
    my $p = try run 'git', '-C', $dir, 'rev-parse', |@ask, :out, :err;
    return '' without $p;
    my $o = $p.out.slurp(:close).trim;
    $p.err.slurp(:close);
    $p.exitcode == 0 ?? $o !! '';
}

#| The place a directory's work is done in: the repository it is in, or
#| '' when it is in none.  A worktree is its repository, not a place of
#| its own, so what is learnt in one is kept where the others find it.
sub place-of(Str $workspace --> Str) is export {
    return '' if $workspace eq '' || !$workspace.IO.d;
    my $common = git-says($workspace, '--path-format=absolute', '--git-common-dir');
    return $common.IO.parent.Str if $common ne '' && $common.IO.basename eq '.git';
    git-says($workspace, '--show-toplevel');
}

#| What a place is called on a screen: its directory's name.
sub place-name(Str $place --> Str) is export { $place eq '' ?? '' !! $place.IO.basename }

# ------------------------------------------------------------------ lessons

sub lessons-dir(Str $place --> IO::Path) is export { $place.IO.add('.321').add('lessons') }

my sub short-id(--> Str) { ('a'..'z', '2'..'9').flat.roll(6).join }

#| The lessons of a place, each with the file it is kept in.  No place,
#| no lessons.  A lesson read from a knowledge store says whose it is.
sub lessons(Str $place, Str :$owner = '' --> List) is export {
    return () if $place eq '' || !lessons-dir($place).d;
    my @l;
    for lessons-dir($place).dir(test => / '.json' $ /).sort -> $f {
        my $doc = read-doc($f) // next;
        @l.push(%( |$doc, :$place, file => $f.Str, |($owner ne '' ?? (:$owner) !! ()) ));
    }
    @l.List;
}

sub lesson(Str $place, Str $id) is export {
    lessons($place).first({ (.<id> // '') eq $id });
}

# ------------------------------------------------- scopes wider than a repository

constant LABEL-CONFIDENTIAL is export = 'confidential';

#| A lesson's label.  Every lesson is confidential to its scope; one
#| written before labels were kept is read the same way.  There is no
#| label that makes a lesson anyone's to read: wider is a skill a person
#| makes of it, and says so by name.
sub lesson-label(%l --> Str) is export { LABEL-CONFIDENTIAL }

#| Whose a lesson is: the store's name, or the repository's.
sub lesson-owner(%l --> Str) is export {
    (%l<owner> // '') ne '' ?? %l<owner>.Str !! place-name((%l<place> // '').Str);
}

my sub tidy-path(Str $p --> Str) { $p.chars > 1 ?? $p.subst(/ '/'+ $ /, '') !! $p }

#| A path as the system itself names it, links followed, so two spellings
#| of one directory compare equal (macOS keeps /var under /private/var).
#| One that is not there is only tidied.
my sub real-path(Str $p --> Str) {
    my $t = tidy-path($p);
    $t.IO.e ?? $t.IO.resolve.Str !! $t;
}

#| The knowledge stores policy names, each as written and checked: a
#| name, the directory its owner keeps it in, and the places that may
#| draw on it.  One that is not whole is left out, with why.
#| Returns (stores, problems).
sub knowledge-stores(%policy --> List) is export {
    my (@ok, @bad, %seen);
    for @(%policy<knowledge> // []).grep(Associative) -> %k {
        my $name = (%k<name> // '').Str;
        my $path = (%k<path> // '').Str;
        my $why = store-problem($name, $path, %seen);
        if $why { @bad.push($why); next }
        my @places = @(%k<places> // []).map(*.Str).grep(*.starts-with('/'));
        @ok.push(%(
            :$name,
            path   => tidy-path($path),
            places => @places.List,
            |((%k<providers>:exists) ?? (providers => @(%k<providers> // []).map(*.Str).List) !! ()),
        ));
    }
    (@ok.List, @bad.List);
}

#| Why a knowledge store as policy names it cannot be drawn on, or '' when
#| it can: its name, a name given twice (%seen counts the names read so
#| far), or a path that is not absolute.
my sub store-problem(Str $name, Str $path, %seen --> Str) {
    return phrase('learning.not-a-name-for-a-knowledge-store', :$name)
        if $name !~~ / ^ <[a..z0..9]> <[a..z0..9-]> ** 0..47 $ /;
    return phrase('learning.the-knowledge-store-is-named-twice', :$name) if %seen{$name}++;
    return phrase('learning.the-knowledge-store-needs-its-path', :$name) unless $path.starts-with('/');
    '';
}

#| May work in this place draw on this store?  Only where the store's
#| owner listed the place: by its own path, or under a directory listed
#| with a closing slash.  The store itself is a place that may.
sub store-serves(%store, Str $place --> Bool) is export {
    return False if $place eq '';
    my $here = real-path($place);
    return True if $here eq real-path(%store<path>.Str);
    so @(%store<places> // []).first(-> $p {
        $p.ends-with('/') ?? ($here ~ '/').starts-with(real-path($p) ~ '/') !! real-path($p) eq $here
    });
}

#| The providers knowledge may go to when it is drawn from these stores:
#| the ones every store that names any allows, or Nil when none of them
#| names any.  A run's package carries the answer (context.providers),
#| and the work is placed only on a harness that reaches no other.
sub stores-providers(@stores) is export {
    my @limited = @stores.grep({ .<providers>:exists });
    return Nil unless @limited;
    my @allowed = @(@limited[0]<providers>);
    for @limited.skip(1) -> %s { @allowed = @allowed.grep({ $_ ∈ @(%s<providers> // []) }) }
    @allowed.unique.sort.List;
}

#| The stores a place may draw on, under this policy.
sub stores-for(%policy, Str $place --> List) is export {
    knowledge-stores(%policy)[0].grep({ store-serves($_, $place) }).List;
}

#| Has a lesson's time run out?  One with no end has not.
sub lesson-expired(%l, Str :$today = Date.today.Str --> Bool) is export {
    my $e = (%l<expires> // '').Str;
    $e ne '' && $e lt $today;
}

#| Every lesson work in a place may be told: the repository's, then
#| those of each store that names it.  One id, one lesson: where a store
#| holds an id the repository has too, the nearer one stands.
sub lessons-in-reach(Str $place, %policy --> List) is export {
    my @l = lessons($place);
    my %have = @l.map({ (.<id> // '').Str => True });
    for stores-for(%policy, $place) -> %s {
        next if %s<path> eq tidy-path($place);
        @l.append(lessons-not-yet-had(%s, %have));
    }
    @l.List;
}

#| A store's lessons whose ids are not among those already had.  Each one
#| taken is had from then on, so of two lessons with one id the nearer stands.
my sub lessons-not-yet-had(%store, %have --> List) {
    my @new;
    for lessons(%store<path>, owner => %store<name>) -> %x {
        next if %have{(%x<id> // '').Str}++;
        @new.push(%x);
    }
    @new.List;
}

#| Who may be told a lesson, in words: the runs of its repository, or of
#| the places its store lists.
sub lesson-access(%l, %policy --> Str) is export {
    my $owner = (%l<owner> // '').Str;
    return phrase('learning.told-to-runs-in-its-repository', repository => place-name((%l<place> // '').Str))
        if $owner eq '';
    my $store = knowledge-stores(%policy)[0].first({ .<name> eq $owner });
    return phrase('learning.told-to-no-run') without $store;
    my $places = @($store<places>)
        .map({ .ends-with('/') ?? phrase('learning.any-repository-under', directory => $_) !! place-name($_) })
        .join(', ') || phrase('learning.no-place-yet');
    my $sent-to = ($store<providers>:exists)
        ?? and-sent-only-to(@($store<providers>))
        !! '';
    phrase('learning.told-to-runs-in-the-places-listed', :$places) ~ $sent-to;
}

#| A new lesson for a place, on trial: it is tried from the next run
#| there that it applies to.  The scope says when it applies; the
#| provenance, where it came from.  When it holds and why may be said too.
sub add-lesson(Str $place, Str $text, %scope, %provenance, Str :$when = '', Str :$because = '',
               Str :$expires = '', Str :$owner = '' --> Hash) is export {
    die phrase('learning.a-lesson-is-kept-in-a-repository') if $place eq '';
    die phrase('learning.not-a-day', given => $expires) if $expires ne '' && !(try Date.new($expires)).defined;
    die phrase('learning.the-words-carry-a-secret')
        if secret-in("$text $when $because");
    my $d = lessons-dir($place);
    $d.parent.mkdir unless $d.parent.d;
    $d.mkdir unless $d.d;
    my %l =
        schema          => SCHEMA-LESSON,
        id              => short-id(),
        text            => $text,
        scope           => %scope,
        state           => 'trial',
        confidentiality => LABEL-CONFIDENTIAL,
        provenance      => %( |%provenance, at => now-to-the-second() );
    %l<when> = $when if $when ne '';
    %l<because> = $because if $because ne '';
    %l<expires> = $expires if $expires ne '';
    write-doc($d.add("{%l<id>}.json"), %l);
    %( |%l, :$place, file => $d.add("{%l<id>}.json").Str, |($owner ne '' ?? (:$owner) !! ()) );
}

my sub stored(%l --> Hash) { %( %l.grep({ .key ne 'place' && .key ne 'file' && .key ne 'owner' }) ) }

#| A change of state, with who made it: a person by name, or
#| EVIDENCE when the runs made it (review-lessons, below).
sub set-lesson-state(%l, Str $state, Str $why = '', Str :$by = '', :%figures) is export {
    my %n = stored(%l);
    %n<state> = $state;
    my @h = @(%n<history> // []);
    @h.push(%(
        state => $state,
        at    => now-to-the-second(),
        why   => $why,
        |($by ne '' ?? (by => $by) !! ()),
        |(%figures ?? (figures => %figures) !! ()),
    ));
    %n<history> = @h;
    write-doc(%l<file>.IO, %n);
    %(
        |%n,
        place => %l<place>,
        file  => %l<file>,
        |((%l<owner> // '') ne '' ?? (owner => %l<owner>) !! ()),
    );
}

sub remove-lesson(%l) is export { %l<file>.IO.unlink }

#| A lesson that went into a skill says which: it is still told as before.
sub mark-in-skill(%l, Str $skill) is export {
    my %n = stored(%l);
    %n<skills> = [ |@(%l<skills> // []).grep(* ne $skill), $skill ];
    write-doc(%l<file>.IO, %n);
}

#| Does a lesson apply to this piece of work in its place?  Every scope it
#| states must match; a scope it does not state is not asked.  A reverted
#| lesson applies to nothing.
sub lesson-applies(%l, Str :$agent = '', :@skills) is export {
    return False if (%l<state> // '') eq 'reverted';
    return False if lesson-expired(%l);
    my %s = %l<scope> ~~ Associative ?? %l<scope>.Hash !! {};
    return False if (%s<agent> // '') ne '' && %s<agent> ne $agent && !$agent.ends-with('/' ~ %s<agent>);
    return False if (%s<skill> // '') ne '' && !@skills.first({ $_ eq %s<skill> }).defined;
    True;
}

sub scope-text(%l --> Str) is export {
    my %s = %l<scope> ~~ Associative ?? %l<scope>.Hash !! {};
    my @p;
    @p.push(phrase('learning.scoped-to-the-agent', agent => %s<agent>)) if (%s<agent> // '') ne '';
    @p.push(phrase('learning.scoped-to-the-skill', skill => %s<skill>)) if (%s<skill> // '') ne '';
    @p ?? @p.join(', ') !! phrase('learning.every-agent');
}

#| What a run in a place is told of the lessons learnt there: the lines,
#| and the ids of the lessons among them.  Kept lessons before those on
#| trial, the newest first, LESSONS-CAP at most; never a reverted or an
#| expired one, and never a lesson of any other place.  With a policy,
#| the lessons of the stores that name this place are told too.  The
#| third thing returned is the providers those lessons may go to, when a
#| store they came from names any (stores-providers), and Nil otherwise:
#| the package carries it, so the work is placed only where they may go.
#| They are said as what is known, not as orders.
sub known-lines(Str $place, Str :$agent = '', :@skills, :%policy --> List) is export {
    my @all = lessons($place);
    my %have = @all.map({ (.<id> // '').Str => True });
    my %store;
    for stores-for(%policy, $place) -> %s {
        next if %s<path> eq tidy-path($place);
        %store{%s<name>} = %s;
        @all.append(lessons-not-yet-had(%s, %have));
    }
    my @mine = @all.grep({ lesson-applies($_, :$agent, :@skills) });
    my sub newest(@l) { @l.sort({ ((.<provenance> // {})<at> // '').Str }).reverse }
    my @kept = newest(@mine.grep({ (.<state> // '') eq 'kept' }));
    my @on-trial = newest(@mine.grep({ (.<state> // '') ne 'kept' }));
    my @told = (|@kept, |@on-trial).head(LESSONS-CAP);
    (@told.map({ told-as-known($_) }).List,
     @told.map(*<id>.Str).List,
     stores-providers(@told.map({ (.<owner> // '').Str }).grep(* ne '').unique.map({ %store{$_} })));
}

#| One lesson as a run is told it: whose it is, and that it is advice.
my sub told-as-known(%l --> Str) {
    my $whose = (%l<owner> // '') ne ''
        ?? phrase('learning.a-lesson-of-a-store', owner => %l<owner>)
        !! phrase('learning.a-lesson-learnt-in-this-repository');
    phrase('learning.told-as-advice', :$whose, lesson => %l<text>);
}

#| Why these words should not go into a file other people read, or
#| nothing when no reason is seen: a path, an address or a secret in them
#| is somebody's machine or account showing through.  This is a guard for
#| an honest mistake, not a proof that the words are safe: a person still
#| reads them before they go anywhere.
sub private-in(Str $text --> List) is export {
    my @why;
    @why.push(phrase('learning.it-names-a-path-on-a-machine'))
        if $text ~~ / [ ^ | <[\s"'(=]> ] [ '/' | '~/' ] <[\w.-]>+ '/' <[\w.-]> /;
    @why.push(phrase('learning.it-carries-a-web-address')) if $text ~~ / <[a..z]>+ '://' /;
    @why.push(phrase('learning.it-carries-an-email-address')) if $text ~~ / <[\w.+-]>+ '@' <[\w-]>+ '.' <[\w]> /;
    @why.push(phrase('learning.it-carries-what-looks-a-secret')) if secret-in($text);
    @why.List;
}

#| Do these words carry what looks like a secret?  A lesson file is
#| committed with the repository, so one is never written into it.
sub secret-in(Str $text --> Bool) is export {
    so $text ~~ / [ 'sk-' | 'ghp_' | 'xox' <[bpa]> '-' | 'AKIA' ] <[\w-]> ** 8..* /
        || $text ~~ / <[A..Za..z0..9+/_-]> ** 32..* /;
}

# ------------------------------------------------- what was applied, and what came of it

sub applied-file(IO::Path $home --> IO::Path) is export { $home.add('learn').add('applied.ndjson') }

#| A run built on this machine: the place it works in, and the lessons
#| and skills it was started with.
sub record-applied(IO::Path $home, Str $run-id, Str :$agent = '', Str :$place = '', Str :$harness = '',
                   :@lessons, :@skills) is export {
    return if $place eq '' && !@lessons && !@skills;
    private-dir($home);
    private-dir($home.add('learn'));
    append-line(applied-file($home), %(
        runId   => $run-id,
        agent   => $agent,
        place   => $place,
        harness => $harness,
        lessons => [ |@lessons ],
        skills  => [ |@skills ],
        at      => now-to-the-second(),
    ));
}

# --------------------------------------------------------------------- work

#| One run as the sums need it.  Tokens and money are Int/Numeric when
#| the harness reported them and undefined when it did not: never zero.
class Work is export {
    has Str $.id;
    has Str $.agent = '';
    has Str $.harness = '';
    has Str $.status = '';
    has Str $.basis = '';
    has $.usd;
    has $.tokens;
    has Numeric $.seconds = 0;
    has Int $.attempts = 0;
    has Str $.place = '';         # the repository it worked in, '' when nothing here says
    has @.lessons;
    has Str $.outcome = '';       # accepted | rejected | corrected | '' for unknown
    has Str $.cause = '';         # what the outcome said went wrong, '' when it said nothing
    has Str $.version = '';       # the agent's, as its receipt gave it
    has Str $.digest = '';
    has Str $.ended = '';
    has Str $.receipt-digest = '';  # what the receipt's signature is over
    has Str $.signature = '';       # its value, '' for a receipt nobody signed
    has Str $.signed-by = '';       # the id of the key that signed it
    has DateTime $.started;
    has Str $.task = '';            # the kind of work, as the plan read it
    has Str $.profile = '';         # the configuration the run ended on
    has Str $.model = '';           # the model's name there, '' when the harness used its own
    has Str $.effort = '';
    has $.driven;                   # steers and answers a person gave it; undefined when nobody said
    method who(--> Str) { $!agent.contains('/') ?? $!agent.split('/').tail !! $!agent }
    method finished(--> Bool) { so $!status eq 'completed' | 'no_change' }
}

# ------------------------------------------------- lessons from what people said

