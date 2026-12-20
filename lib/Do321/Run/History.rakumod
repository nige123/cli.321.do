# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::History;

use Do321::JSON;
use Do321::Screen;

#| What the crew has actually done, read from the receipts.
#|
#| A receipt per run is already written; nobody could see them.  This
#| reads them back as facts - never as an opinion about whether the work
#| was any good, which no receipt can say.
#|
#| Two honesty rules it keeps, because a history is where they are easiest
#| to break:
#|
#|   an outcome is the receipt's own word.  'completed' and 'no change'
#|   are not the same thing and are never added together.
#|
#|   a total is only of what was measured.  Where a harness reported no
#|   cost, that run is counted as unreported, not as nothing
#|   (cost-carries-its-basis.cli.321.do).

#| One run, as a person would want it listed.
class Run is export {
    has Str      $.id is required;
    has Str      $.agent = '';
    has Str      $.objective = '';
    has Str      $.status = '';
    has Str      $.summary = '';
    has DateTime $.started;
    has Numeric  $.seconds = 0;
    has Numeric  $.usd = 0;
    has Str      $.basis = '';
    has Str      $.receipt = '';
    has Str      $.waiting = '';
    #| The model, effort and profile the receipt's plan was pinned to; ''
    #| for a run that had no plan or named no model.
    has Str      $.model = '';
    has Str      $.effort = '';
    has Str      $.profile = '';

    #| The word the screen says, and the mark it takes with it.
    method state(--> Str) { state-of($!status) }
    #| The crew member's short name: the last part of the id, which is
    #| what a person types.
    method who(--> Str) { $!agent.contains('/') ?? $!agent.split('/').tail !! $!agent }
}

my sub stamp(Str $iso --> DateTime) {
    try DateTime.new($iso) // DateTime.new(0);
}

#| read-runs and tally carry the ':read' tag as well as the default, so a
#| caller can take the two readers without this module's when-text, which
#| is not the only one in the program.
#| The runs under a directory, newest first.  A run id is a ULID, so the
#| directory names already sort chronologically and the newest can be read
#| without touching the other nine hundred.  Reading stops at the window,
#| or at the cap, whichever comes first.
sub read-runs(
    IO::Path $dir,
    Int :$days = 7,
    Str :$agent = '',
    Int :$cap = 500,
    DateTime :$now = DateTime.now,
    --> List
) is export(:DEFAULT, :read) {
    return () unless $dir.d;
    my @out;
    my $floor = $now.earlier(:$days);
    for $dir.dir.grep(*.d).map(*.basename).sort.reverse -> $id {
        last if @out.elems >= $cap;
        my $doc = receipt-in($dir.add($id));
        next without $doc;
        # the names are in order, so the first run older than the window
        # is the last one worth opening
        last if stamp(($doc<startedAt> // '').Str) < $floor;
        next unless is-by($doc, $agent);
        @out.push(run-read-from($dir.add($id), $id, $doc));
    }
    @out.List;
}

#| A run's receipt as a document, or nothing when it has none that reads.
my sub receipt-in(IO::Path $run-dir) {
    my $r = $run-dir.add('receipt.json');
    return Nil unless $r.e;
    my $doc = try parse-json($r.slurp);
    $doc ~~ Associative ?? $doc !! Nil;
}

#| Whether a receipt is the named agent's: by its whole id, or its name alone.
my sub is-by($doc, Str $agent --> Bool) {
    my $who = (($doc<agent> // {})<id> // '').Str;
    !($agent ne '' && $who ne $agent && !$who.ends-with("/$agent"));
}

#| What a run was asked, from the package kept beside its receipt.
my sub objective-in(IO::Path $run-dir --> Str) {
    my $wp = $run-dir.add('work-package.json');
    return '' unless $wp.e;
    my $w = try parse-json($wp.slurp);
    $w ~~ Associative ?? (($w // {})<objective> // '').Str !! '';
}

my sub run-read-from(IO::Path $run-dir, Str $id, $doc --> Run) {
    my $started = stamp(($doc<startedAt> // '').Str);
    my $ended = stamp(($doc<endedAt> // '').Str);
    my $plan = $doc<plan> ~~ Associative ?? $doc<plan> !! {};
    Run.new(
        :$id,
        agent     => (($doc<agent> // {})<id> // '').Str,
        objective => objective-in($run-dir),
        status    => ($doc<status> // '').Str,
        summary   => ($doc<summary> // '').Str,
        :$started,
        seconds   => $ended > $started ?? ($ended - $started) !! 0,
        usd       => (($doc<cost> // {})<usd> // 0),
        basis     => (($doc<cost> // {})<basis> // '').Str,
        receipt   => $run-dir.add('receipt.json').Str,
        waiting   => (($doc<stop> // {})<reason> // '').Str,
        model     => ($plan<modelName> // '').Str,
        effort    => ($plan<effort> // '').Str,
        profile   => ($plan<profile> // '').Str,
    );
}

#| What the runs add up to.  Each outcome counted under its own word, and
#| the spend split into what was measured and what was not.
sub tally(@runs --> Hash) is export(:DEFAULT, :read) {
    my %by;
    %by{.state}++ for @runs;
    my @measured = @runs.grep({ .basis eq 'harness' });
    my @unreported = @runs.grep({ .basis eq 'unreported' });
    my @free = @runs.grep({ .basis eq 'none' });
    # A basis we do not know is not a basis we may ignore: every run lands
    # in exactly one of these four, and the screen says all four, so a
    # total can never quietly account for fewer runs than there are
    # (cost-carries-its-basis.cli.321.do).
    my @unstated = @runs.grep({ !(.basis eq any(<harness unreported none>)) });
    %(
        runs       => @runs.elems,
        by         => %by,
        measured   => ([+] @measured.map(*.usd)) // 0,
        measured-runs => @measured.elems,
        unreported => @unreported.elems,
        modelless  => @free.elems,
        unstated   => @unstated.elems,
        waiting    => @runs.grep({ .state eq 'blocked' }).elems,
    );
}

#| How long ago, as a person says it.
sub when-text(DateTime $then, DateTime :$now = DateTime.now --> Str) is export {
    my $s = ($now - $then).Int;
    return 'just now'                      if $s < 90;
    return "{($s / 60).round} min ago"     if $s < 5400;
    return "{($s / 3600).round} hours ago" if $s < 172800;
    "{($s / 86400).round} days ago";
}
