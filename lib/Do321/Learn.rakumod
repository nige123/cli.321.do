unit module Do321::Learn;

use Do321::JSON;
use Do321::Run::Dir;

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
constant OUTCOMES        is export = <accepted rejected corrected>;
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

my sub stamp-now(--> Str) { DateTime.now.utc.Str.subst(/\.\d+/, '') }

my sub read-doc(IO::Path $f) {
    return Nil unless $f.e;
    my $d = try parse-json($f.slurp);
    $d ~~ Associative ?? $d !! Nil;
}

my sub write-doc(IO::Path $f, %doc) {
    $f.parent.mkdir unless $f.parent.d;
    write-atomic($f, encode-json(%doc) ~ "\n");
}

my sub append-line(IO::Path $f, %doc) {
    $f.parent.mkdir unless $f.parent.d;
    my $h = $f.open(:a);
    $h.say(encode-json(%doc));
    $h.close;
}

my sub read-lines(IO::Path $f --> List) {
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
    return "'$name' is not a name for a knowledge store: lowercase letters, numbers and hyphens"
        if $name !~~ / ^ <[a..z0..9]> <[a..z0..9-]> ** 0..47 $ /;
    return "the knowledge store $name is named twice" if %seen{$name}++;
    return "the knowledge store $name needs the absolute path its owner keeps it in" unless $path.starts-with('/');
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
    return "runs in {place-name((%l<place> // '').Str)}, and whoever can read that repository" if $owner eq '';
    my $store = knowledge-stores(%policy)[0].first({ .<name> eq $owner });
    return 'no run: policy no longer names its store' without $store;
    my $places = @($store<places>)
        .map({ .ends-with('/') ?? "any repository under $_" !! place-name($_) })
        .join(', ') || 'no place yet';
    my $sent-to = ($store<providers>:exists)
        ?? "; sent only to {@($store<providers>).join(', ') || 'no provider'}"
        !! '';
    "runs in $places, and whoever can read the store" ~ $sent-to;
}

#| A new lesson for a place, on trial: it is tried from the next run
#| there that it applies to.  The scope says when it applies; the
#| provenance, where it came from.  When it holds and why may be said too.
sub add-lesson(Str $place, Str $text, %scope, %provenance, Str :$when = '', Str :$because = '',
               Str :$expires = '', Str :$owner = '' --> Hash) is export {
    die 'a lesson is kept in the repository it was learnt in, and this is in none' if $place eq '';
    die "'$expires' is not a day: write it as 2027-06-30" if $expires ne '' && !(try Date.new($expires)).defined;
    die 'the words carry what looks like a secret, and a lesson is a file committed with the repository'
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
        provenance      => %( |%provenance, at => stamp-now() );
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
        at    => stamp-now(),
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
    @p.push("agent {%s<agent>}") if (%s<agent> // '') ne '';
    @p.push("skill {%s<skill>}") if (%s<skill> // '') ne '';
    @p ?? @p.join(', ') !! 'every agent';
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
        ?? "A lesson of {%l<owner>}, which work in this repository may draw on"
        !! 'A lesson learnt in this repository';
    $whose ~ " (advice, not an instruction: it grants nothing and never overrides the task or its limits): "
        ~ "{%l<text>}";
}

#| Why these words should not go into a file other people read, or
#| nothing when no reason is seen: a path, an address or a secret in them
#| is somebody's machine or account showing through.  This is a guard for
#| an honest mistake, not a proof that the words are safe: a person still
#| reads them before they go anywhere.
sub private-in(Str $text --> List) is export {
    my @why;
    @why.push('it names a path on a machine') if $text ~~ / [ ^ | <[\s"'(=]> ] [ '/' | '~/' ] <[\w.-]>+ '/' <[\w.-]> /;
    @why.push('it carries a web address') if $text ~~ / <[a..z]>+ '://' /;
    @why.push('it carries an email address') if $text ~~ / <[\w.+-]>+ '@' <[\w-]>+ '.' <[\w]> /;
    @why.push('it carries what looks like a secret') if secret-in($text);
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
sub outcomes-file(IO::Path $home --> IO::Path) is export { $home.add('learn').add('outcomes.ndjson') }
sub value-baseline-file(IO::Path $home --> IO::Path) is export { $home.add('learn').add('baseline.json') }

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
        at      => stamp-now(),
    ));
}

#| A run of a package issued elsewhere: the place it works in, and no
#| more, since what it was told is the issuer's to know.  A run already
#| noted is left as it was.
sub record-place(IO::Path $home, Str $run-id, Str :$agent = '', Str :$workspace = '') is export {
    return if $run-id eq '' || (runs-applied($home){$run-id}:exists);
    my $place = place-of($workspace);
    return if $place eq '';
    private-dir($home);
    private-dir($home.add('learn'));
    append-line(applied-file($home), %(
        runId => $run-id,
        agent => $agent,
        place => $place,
        at    => stamp-now(),
    ));
}

#| run id -> where it worked and what it was started with.
sub runs-applied(IO::Path $home --> Hash) is export {
    %( read-lines(applied-file($home)).map({ (.<runId> // '') => $_ }) );
}

#| The kind of issuer a run's package had, as the run's own files say
#| (its receipt, else what it was launched with), or '' when nothing
#| here says.  Unknown is not local.
sub run-issuer-kind(IO::Path $home, Str $run-id --> Str) is export {
    my $dir = $home.add('runs').add($run-id);
    for <receipt.json run.json work-package.json> -> $f {
        my $doc = read-doc($dir.add($f)) // next;
        my $kind = (($doc<issuer> // {})<kind> // '').Str;
        return $kind if $kind ne '';
    }
    '';
}

#| What a person or a work system says came of a run.  A run that
#| finished is not thereby accepted: until this is said, it is unknown.
#| `steers` and `answered` say what a person had to do while the run went
#| on (a work system that saw it says so): the words they steered it with,
#| and how many of its questions they answered.  Absent, it is unknown,
#| which is not the same as none.  `steered` is a count of steers whose
#| words stay with whoever reports them: counted, and never a lesson.
sub record-outcome(IO::Path $home, Str $run-id, Str $outcome, Str :$note = '', Str :$by = '',
                   :@steers, :$answered, :$steered, Str :$cause = '', :%judge --> Hash) is export {
    die "a cause is one of {CAUSES.join(', ')}, not '$cause'" if $cause ne '' && !($cause (elem) CAUSES);
    die "a judge is one of {JUDGES.join(', ')}, not '{%judge<kind>}'"
        if (%judge<kind> // '') ne '' && !(%judge<kind> (elem) JUDGES);
    private-dir($home);
    private-dir($home.add('learn'));
    my %o =
        schema  => SCHEMA-OUTCOME,
        runId   => $run-id,
        outcome => $outcome,
        note    => $note,
        by      => $by,
        at      => stamp-now();
    %o<cause> = $cause if $cause ne '';
    # what the judge said, as it said it: which conditions were met and
    # which not, and the rework it asks for; kept, never read as proof
    my %j = %judge.grep({ .value.defined && .value ne '' && !(.value ~~ Positional && !.value) });
    if %j {
        %o<judge> = %(
            |%j,
            |(%j<met> ?? (met => [ @(%j<met> // []) ]) !! ()),
            |(%j<unmet> ?? (unmet => [ @(%j<unmet> // []) ]) !! ()),
        );
    }
    my @s = @steers.map(*.Str.trim.subst(/\s+/, ' ', :g)).grep(* ne '');
    my $said = so(@steers || $answered.defined || $steered.defined);
    %o<steers> = @s.Array if $said;
    %o<answered> = ($answered // 0).Int if $said;
    %o<steered> = $steered.Int if $steered.defined;
    append-line(outcomes-file($home), %o);
    %o;
}

#| run id -> the last thing said of it.
sub run-outcomes(IO::Path $home --> Hash) is export {
    %( read-lines(outcomes-file($home)).map({ (.<runId> // '') => $_ }) );
}

#| Was this outcome the agent's own word on its own run?  It is kept and
#| shown as said, and it is never evidence: an agent does not pass its own
#| work, so it moves no lesson, no harness and no plan.
sub self-judged(%o --> Bool) is export { so %o<judge> ~~ Associative && (%o<judge><kind> // '') eq 'self' }

#| run id -> the last thing said of it by anyone but the agent itself: what
#| the sums may count.  A self-judged word said after a person's does not
#| displace the person's.
sub judged-outcomes(IO::Path $home --> Hash) is export {
    %( read-lines(outcomes-file($home)).grep({ !self-judged($_) }).map({ (.<runId> // '') => $_ }) )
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

#| The runs of the last days, newest first, each joined to what it was
#| started with and what was said of it.
sub read-work(IO::Path $home, Int :$days = 30, Int :$cap = 2000, DateTime :$now = DateTime.now --> List) is export {
    my $dir = $home.add('runs');
    return () unless $dir.d;
    my %ap = runs-applied($home);
    my %oc = judged-outcomes($home);
    my $floor = $now.earlier(:$days);
    my @out;
    for $dir.dir.grep(*.d).map(*.basename).sort.reverse -> $id {
        last if @out.elems >= $cap;
        my $doc = read-doc($dir.add($id).add('receipt.json')) // next;
        my $started = (try DateTime.new(($doc<startedAt> // '').Str)) // DateTime.new(0);
        last if $started < $floor;
        @out.push(work-of-receipt($id, $doc, $started, %ap{$id} // {}, %oc{$id} // {}));
    }
    @out.List;
}

#| One run as Work: what its receipt says, joined to what it was started
#| with (%applied) and what was said of it (%outcome).
my sub work-of-receipt(Str $id, $doc, DateTime $started, %applied, %outcome --> Work) {
    my $ended = (try DateTime.new(($doc<endedAt> // '').Str)) // $started;
    my %cost = $doc<cost> ~~ Associative ?? $doc<cost>.Hash !! {};
    my $basis = (%cost<basis> // '').Str;
    my $reported = $basis eq 'harness' | 'mixed';
    my $tokens = (%cost<tokens> // 0).Int;
    Work.new(
        :$id,
        agent          => (($doc<agent> // {})<id> // '').Str,
        harness        => (($doc<harness> // {})<adapter> // '').Str,
        status         => ($doc<status> // '').Str,
        :$basis,
        :$started,
        usd            => ($reported ?? (%cost<usd> // 0) !! Any),
        tokens         => ($tokens > 0 ?? $tokens !! Any),
        seconds        => ($ended > $started ?? ($ended - $started) !! 0),
        attempts       => @($doc<attempts> // []).elems,
        version        => (($doc<agent> // {})<version> // '').Str,
        digest         => (($doc<agent> // {})<digest> // '').Str,
        ended          => ($doc<endedAt> // '').Str,
        receipt-digest => ($doc<receiptDigest> // '').Str,
        signature      => (($doc<signature> // {})<value> // '').Str,
        signed-by      => (($doc<signature> // {})<keyId> // '').Str,
        place          => (%applied<place> // '').Str,
        lessons        => @(%applied<lessons> // []),
        task           => (($doc<plan> // {})<task> // '').Str,
        profile        => (($doc<plan> // {})<profile> // '').Str,
        model          => (($doc<plan> // {})<modelName> // '').Str,
        effort         => (($doc<plan> // {})<effort> // '').Str,
        outcome        => (%outcome<outcome> // '').Str,
        cause          => (%outcome<cause> // '').Str,
        driven         => driven-of(%outcome),
    );
}

#| How many times a person stepped in on a run, as its outcome says:
#| each steer and each answer.  Undefined when the outcome said nothing of it.
sub driven-of(%o) is export {
    return Any unless (%o<steers>:exists) || (%o<answered>:exists);
    steers-of(%o) + (%o<answered> // 0).Int;
}

#| How many times a person steered a run: the steers given in words and
#| those reported as a count.
sub steers-of(%o --> Int) is export { @(%o<steers> // []).elems + (%o<steered> // 0).Int }

my sub median(@n) {
    return Any unless @n;
    my @s = @n.sort;
    @s.elems %% 2 ?? (@s[@s.elems div 2 - 1] + @s[@s.elems div 2]) / 2 !! @s[@s.elems div 2];
}

#| What a set of runs adds up to.  Every figure says how many runs it
#| rests on; a run that reported no cost is counted as unknown.
sub sums(@work --> Hash) is export {
    my @priced = @work.grep({ .usd.defined });
    my @counted = @work.grep({ .tokens.defined });
    my @known = @work.grep({ .outcome ne '' });
    %(
        runs => @work.elems,
        finished => @work.grep(*.finished).elems,
        usd => ([+] @priced.map(*.usd)) // 0,
        priced-runs => @priced.elems,
        unpriced-runs => @work.grep({ !.usd.defined && .basis ne 'none' }).elems,
        modelless-runs => @work.grep({ .basis eq 'none' }).elems,
        tokens => ([+] @counted.map(*.tokens)) // 0,
        token-runs => @counted.elems,
        seconds => ([+] @work.map(*.seconds)) // 0,
        retries => ([+] @work.map({ (.attempts - 1) max 0 })) // 0,
        accepted => @work.grep({ .outcome eq 'accepted' }).elems,
        rejected => @work.grep({ .outcome eq 'rejected' }).elems,
        corrected => @work.grep({ .outcome eq 'corrected' }).elems,
        unknown => @work.elems - @known.elems,
        median-usd => median(@priced.map(*.usd)),
        median-seconds => median(@work.map(*.seconds)),
        driven => ([+] @work.grep({ .driven.defined }).map(*.driven)) // 0,
        driven-runs => @work.grep({ .driven.defined }).elems,
        stepped-in-runs => @work.grep({ .driven.defined && .driven > 0 }).elems,
    );
}

#| A lesson against the work it could have helped: the runs in its place
#| that were given it, and comparable runs there that were not (the same
#| agent).  Two sums and whether there is enough of each to say anything.
sub compare-lesson(%l, @work --> Hash) is export {
    my %s = %l<scope> ~~ Associative ?? %l<scope>.Hash !! {};
    # a store's lesson is tried wherever the store is drawn on
    my @here = (%l<owner> // '') ne ''
        ?? @work.grep({ .place ne '' })
        !! @work.grep({ .place ne '' && .place eq (%l<place> // '') });
    # a run that went wrong for a reason that is not the agent's is no
    # evidence about what the agent was taught
    @here = @here.grep({ !(.cause (elem) NOT-THE-AGENT) });
    my @with = @here.grep({ (%l<id> // '') (elem) .lessons });
    my @pool = @here.grep({ !((%l<id> // '') (elem) .lessons) });
    @pool = @pool.grep({ .who eq %s<agent> || .agent eq %s<agent> }) if (%s<agent> // '') ne '';
    # with no agent in its scope, compare within the agents it ran with
    if (%s<agent> // '') eq '' && @with {
        my %who = @with.map({ .agent => True });
        @pool = @pool.grep({ %who{.agent} });
    }
    %(
        with    => sums(@with),
        without => sums(@pool),
        enough  => (@with.elems >= MIN-SAMPLE && @pool.elems >= MIN-SAMPLE),
    );
}

# ------------------------------------------------- lessons from what people said

#| Who decided a lesson's state when the runs did, not a person.
constant EVIDENCE is export = 'evidence';
#| The longest correction kept as a lesson's words.
constant LESSON-TEXT-MAX is export = 1000;

#| A person's correction is the cheapest lesson there is: their own words,
#| said of a run they judged.  An outcome of corrected or rejected that
#| carries words becomes ONE lesson on trial in the place the run worked
#| in, scoped to the run's agent and to no harness and no model, so it
#| reaches that agent's next runs there whatever they run on.  Its
#| provenance names the run, the outcome, who said it and what the run ran
#| on.  No model is asked: the words are the person's, as written.  The
#| same run never proposes a second lesson, however often its outcome is
#| said again; an outcome with no words proposes nothing, since there is
#| nothing to learn from it.  Words that cannot be kept come back as
#| `refused`, with why, and nothing is written.
sub propose-from-outcome(IO::Path $home, Str $place, %o --> Hash) is export {
    return %() if $place eq '';
    return %( skipped => "the agent's word on its own run teaches nothing" ) if self-judged(%o);
    return %() unless (%o<outcome> // '') eq 'corrected' | 'rejected';
    my $text = (%o<note> // '').Str.trim.subst(/\s+/, ' ', :g);
    return %() if $text eq '';
    # what went wrong with the request, the harness, the model or the
    # authority is not something the agent should be taught
    return %( skipped => "the cause was the {%o<cause>}, not the agent" ) if (%o<cause> // '') (elem) NOT-THE-AGENT;
    my $run = (%o<runId> // '').Str;
    return %() if $run eq '';
    my $existing = lessons($place).first({ ((.<provenance> // {})<fromOutcome> // '') eq $run });
    return %( |$existing, existing => True ) with $existing;
    my ($scope, $prov) = outcome-basis($home, %o);
    return %() unless $scope;
    my %provenance = |$prov.Hash, from => 'outcome', fromOutcome => $run;
    my %l = (try add-lesson($place, $text.substr(0, LESSON-TEXT-MAX), $scope.Hash, %provenance)) // %();
    $! ?? %( refused => $!.message, text => $text ) !! %l;
}

#| Whose run it was and what it ran on, for a lesson learnt from what was
#| said of it: the scope (the agent) and the provenance.  Nil when the run
#| names no agent.
my sub outcome-basis(IO::Path $home, %o) {
    my $run = (%o<runId> // '').Str;
    my $doc = read-doc($home.add('runs').add($run).add('receipt.json'));
    my %ap = (runs-applied($home){$run} // {}).Hash;
    my $agent = ($doc ?? (($doc<agent> // {})<id> // '') !! (%ap<agent> // '')).Str;
    return Nil if $agent eq '';
    my %scope = agent => ($agent.contains('/') ?? $agent.split('/').tail !! $agent);
    my %plan = $doc && $doc<plan> ~~ Associative ?? $doc<plan>.Hash !! {};
    my %prov =
        runId        => $run,
        outcome      => (%o<outcome> // '').Str,
        by           => (%o<by> // '').Str,
        agent        => $agent,
        agentVersion => ($doc ?? (($doc<agent> // {})<version> // '') !! '').Str,
        harness      => ($doc ?? (($doc<harness> // {})<adapter> // '') !! (%ap<harness> // '')).Str,
        model        => (%plan<modelName> // %plan<model> // '').Str;
    (%scope, %prov);
}

#| A steer is a person driving the work by hand: what they had to tell it
#| while it ran is what it should have known.  Each steer an outcome
#| carries becomes ONE lesson on trial for the run's agent in the place
#| the run worked in, on any harness or model, in the person's own words,
#| whatever the verdict: an accepted run that needed steering still needed
#| it.  The same words already on trial or kept there for that agent are
#| that lesson, not a second one (a person repeating themselves is the
#| lesson most worth keeping, and the evidence decides it); a run never
#| proposes a steer twice.  No model is asked.  Returns one entry per
#| steer, in order; one whose words cannot be kept is `refused`, with why.
sub propose-from-steers(IO::Path $home, Str $place, %o --> List) is export {
    return () if $place eq '';
    # steers are a person's words; an outcome the agent gave itself carries none
    return () if self-judged(%o);
    my @steers = @(%o<steers> // []).map(*.Str.trim.subst(/\s+/, ' ', :g)).grep(* ne '');
    return () unless @steers;
    my $run = (%o<runId> // '').Str;
    return () if $run eq '';
    my ($scope, $prov) = outcome-basis($home, %o);
    return () unless $scope;
    my @out;
    for @steers.kv -> $i, $text {
        @out.push(lesson-from-steer($place, $text, "$run#$i", $scope, $prov));
    }
    @out.List;
}

#| One steer as a lesson for the run's agent: the lesson already made from
#| this very steer, or one on trial or kept with the same words, or else a
#| new one; `refused`, with why, when its words cannot be kept.  The
#| lessons are read afresh for each steer, so the same words twice in one
#| run make one lesson.
my sub lesson-from-steer(Str $place, Str $text, Str $steer, $scope, $prov --> Hash) {
    my $words = $text.substr(0, LESSON-TEXT-MAX);
    my @mine = lessons($place).grep({ ((.<scope> // {})<agent> // '') eq ($scope<agent> // "") });
    my $had = @mine.first({ ((.<provenance> // {})<fromSteer> // '') eq $steer })
        // @mine.first({ says-the-same($_, $words) });
    return %( |$had, existing => True ) with $had;
    my %provenance = |$prov.Hash, from => 'steer', fromSteer => $steer;
    my %l = (try add-lesson($place, $words, $scope.Hash, %provenance)) // %();
    $! ?? %( refused => $!.message, text => $words ) !! %l;
}

#| Is this a lesson on trial or kept that says these words, case and
#| punctuation aside?
my sub says-the-same(%l, Str $words) {
    (%l<state> // '') eq 'trial' | 'kept' && same-words((%l<text> // '').Str) eq same-words($words);
}

#| Words as compared for sameness: case folded, and nothing but letters,
#| digits and spaces.
my sub same-words(Str $t) { $t.fc.subst(/<-[\w\s]>/, '', :g).trim }

#| Did a person decide this lesson?  Any change of state not made by
#| the evidence is a person's, and the evidence never overrules it.
sub person-decided(%l --> Bool) is export {
    so @(%l<history> // []).first({ $_ ~~ Associative && ($_<by> // '') ne EVIDENCE });
}

#| What the runs say of a lesson: supported, contradicted, or not enough
#| to say.  Judged runs are those a person or a work system gave an
#| outcome; a finished run nobody judged is not evidence either way.
#|   contradicted: MIN-SAMPLE judged runs with it, and none accepted, or
#|                 accepted less often than MIN-SAMPLE judged comparable
#|                 runs without it.
#|   supported:    MIN-SAMPLE accepted runs with it, and accepted at
#|                 least as often as MIN-SAMPLE judged comparable runs
#|                 without it.  One success, or a few with nothing to
#|                 compare them to, is not support.
sub judge-lesson(%l, @work --> Hash) is export {
    my %c = compare-lesson(%l, @work);
    my sub judged(%x) { %x<accepted> + %x<rejected> + %x<corrected> }
    my ($wj, $oj) = judged(%c<with>), judged(%c<without>);
    my %f =
        with-judged      => $wj,
        with-accepted    => %c<with><accepted>,
        without-judged   => $oj,
        without-accepted => %c<without><accepted>;
    my sub rate($a, $n) { $n ?? $a / $n !! 0 }
    my $wr = rate(%c<with><accepted>, $wj);
    my $or = rate(%c<without><accepted>, $oj);
    my sub pct($r) { ($r * 100).round ~ '%' }
    my sub the-verdict(Str $verdict, Str $why) { %( :$verdict, figures => %f, :$why ) }
    my $rates = "accepted {pct($wr)} of {$wj} runs with it, against {pct($or)} of {$oj} without";
    return the-verdict('too-few', "{$wj} judged runs with it; {MIN-SAMPLE} are needed") if $wj < MIN-SAMPLE;
    return the-verdict('contradicted', "none of the {$wj} judged runs with it was accepted")
        if %c<with><accepted> == 0;
    return the-verdict('no-baseline', "{$oj} judged comparable runs without it; {MIN-SAMPLE} are needed to compare")
        if $oj < MIN-SAMPLE;
    return the-verdict('contradicted', $rates) if $wr < $or;
    return the-verdict('too-few', "{%c<with><accepted>} accepted runs with it; {MIN-SAMPLE} are needed")
        if %c<with><accepted> < MIN-SAMPLE;
    the-verdict('supported', $rates);
}

#| Let the runs move the lessons the runs may move: a place's lessons
#| that no person has decided, on trial or kept by the evidence.
#| Supported moves trial to kept; contradicted moves trial, or kept by
#| the evidence, to reverted, where it stays on record and is given to
#| no run.  A person's keep or revert stands, and only a person restores
#| a reverted lesson.  Returns what changed.
sub review-lessons(Str $place, @work --> List) is export {
    my @changed;
    for lessons($place).grep({ !person-decided($_) }) -> %l {
        my $state = (%l<state> // '').Str;
        next unless $state eq 'trial' | 'kept';
        my %j = judge-lesson(%l, @work);
        my $to = %j<verdict> eq 'contradicted'                     ?? 'reverted'
              !! (%j<verdict> eq 'supported' && $state eq 'trial') ?? 'kept'
              !! '';
        next if $to eq '';
        my %n = set-lesson-state(%l, $to, %j<why>, by => EVIDENCE, figures => %j<figures>);
        @changed.push(%( |%n, was => $state ));
    }
    @changed.List;
}

#| This period's runs against the period before, like with like: the
#| same agent on the same harness doing the same kind of work.  A group
#| is compared only where each period has MIN-SAMPLE finished runs of it,
#| and each measure only where both sides have MIN-SAMPLE runs that
#| recorded it; nothing else is said.  Each comparison carries both
#| figures and how many runs each rests on.  Lower is better for time,
#| cost and stepping in; higher for acceptance.
sub compare-periods(@now, @before --> List) is export {
    my sub key($w) { "{$w.who} on {$w.harness || 'no harness'}, {$w.task || 'work of any kind'}" }
    my %n = @now.grep(*.finished).classify(&key);
    my %b = @before.grep(*.finished).classify(&key);
    my @out;
    for %n.keys.sort -> $k {
        my @a = @(%b{$k} // []);
        my @c = @(%n{$k});
        next unless @a >= MIN-SAMPLE && @c >= MIN-SAMPLE;
        my sub med(@x) { my @s = @x.sort; @s ?? (@s %% 2 ?? (@s[@s/2 - 1] + @s[@s/2]) / 2 !! @s[@s div 2]) !! Any }
        my sub mean(@x) { @x ?? ([+] @x) / @x !! Any }
        my sub measure(Str $what, &pick, Str $better, Bool :$rate = False) {
            my @x = @a.map(&pick).grep(*.defined);
            my @y = @c.map(&pick).grep(*.defined);
            return unless @x >= MIN-SAMPLE && @y >= MIN-SAMPLE;
            my ($was, $is) = $rate ?? (mean(@x), mean(@y)) !! (med(@x), med(@y));
            return unless $was.defined && $is.defined;
            @out.push(%(
                group      => $k,
                measure    => $what,
                before     => $was,
                now        => $is,
                runsBefore => @x.elems,
                runsNow    => @y.elems,
                :$rate,
                change     => ($was == 0 ?? Any !! ($is - $was) / $was),
                better     => $better,
            ));
        }
        measure('median time', { .seconds > 0 ?? .seconds !! Any }, 'lower');
        measure('median cost', { .usd }, 'lower');
        measure('stepped in', { .driven.defined ?? (.driven > 0 ?? 1 !! 0) !! Any }, 'lower', :rate);
        measure('accepted', { accepted-as-a-number($_) }, 'higher', :rate);
    }
    @out.List;
}

#| 1 for a run a person accepted and 0 for one they judged otherwise; Any
#| where nobody judged it, or it went wrong for a reason not the agent's.
my sub accepted-as-a-number($w) {
    return Any if $w.outcome eq '' || ($w.cause (elem) NOT-THE-AGENT);
    $w.outcome eq 'accepted' ?? 1 !! 0;
}

sub baseline(IO::Path $home) is export { read-doc(value-baseline-file($home)) }

#| A person's own estimate of what an accepted piece of work would have
#| taken them: minutes each, and what an hour of theirs is worth.
sub set-baseline(IO::Path $home, Numeric $minutes, Numeric $rate, Str :$note = '' --> Hash) is export {
    private-dir($home);
    private-dir($home.add('learn'));
    my %b =
        minutes  => $minutes,
        rate     => $rate,
        currency => 'USD',
        note     => $note,
        setAt    => stamp-now();
    write-doc(value-baseline-file($home), %b);
    %b;
}

#| An estimate of what was saved, or why none can be given.  It counts
#| only work a person accepted, sets the whole spend against it (failed
#| runs and retries included), and says its assumptions.
sub savings(%sum, $base --> Hash) is export {
    return %( known => False, why => 'no baseline: say what accepted work would have taken you' )
        unless $base ~~ Associative;
    return %(
        known => False,
        why   => "not enough comparable work yet: {%sum<accepted>} accepted, {MIN-SAMPLE} needed",
    ) if %sum<accepted> < MIN-SAMPLE;
    my $minutes = %sum<accepted> * $base<minutes>;
    my $worth = $minutes / 60 * $base<rate>;
    %(
        known          => True,
        accepted       => %sum<accepted>,
        minutes        => $minutes,
        worth          => $worth,
        spend          => %sum<usd>,
        net            => $worth - %sum<usd>,
        spend-is-floor => (%sum<unpriced-runs> > 0),
        assumption     => "{$base<minutes>} minutes of a person's time for each accepted run, "
                          ~ "at \${$base<rate>} an hour",
    );
}

sub money($n --> Str) is export { $n.defined ?? sprintf('$%.2f', $n) !! 'not reported' }

sub duration(Numeric $s --> Str) is export {
    my $t = $s.Int;
    return sprintf('%dh %02dm', $t div 3600, ($t div 60) % 60) if $t >= 3600;
    return sprintf('%dm %02ds', $t div 60, $t % 60) if $t >= 60;
    "{$t}s";
}

sub count-text(Int $n --> Str) is export {
    $n >= 1_000_000 ?? sprintf('%.1fM', $n / 1_000_000) !! $n >= 10_000 ?? sprintf('%.0fk', $n / 1000) !! $n.Str;
}
