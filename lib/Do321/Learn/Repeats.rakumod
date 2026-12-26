# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Repeats;

use Do321::JSON;
use Do321::Clock;
use Do321::Settings;
use Do321::Learn::Files;
use Do321::Learn::Outcomes;
use Do321::Operations::Address;

#| What keeps being done again in a place: the same thing looked up, the
#| same question asked, the same correction given, in piece after piece
#| of work.  Each is a workaround somebody is paying for, and a
#| candidate for an experiment: nothing more.
#|
#| It is a report, made when asked, from what the runs here already
#| recorded: their receipts, their events and what people said of them.
#| It reads no transcript, asks no model, starts nothing and reaches no
#| network.  It counts only what was seen, and says what was not: a
#| harness that shows no tool calls, and the things no run records at
#| all (compaction, a file handed from one agent to another).
#|
#| A piece of work is the operation a run's step belongs to, or the run
#| itself where it acted on no step.  A thing is said to repeat when it
#| was seen in REPEATS-AT-LEAST pieces of work: a heuristic, and shown
#| as one.  The report adds no lesson, grant or tool and changes nothing
#| a run is told.  Everything it reads is of this place, and the one
#| thing it writes (a suggestion a person dismissed) is kept in it.

constant SCHEMA-REPEATS is export = '321.repeats.v1';
constant REPEAT-SIGNALS is export = <looked-up-again asked-again corrected-again>;
#| What no run records, so nothing can be said of it either way.
constant REPEATS-NOT-RECORDED is export = <compaction a-file-handed-between-agents>;

#| Words as compared for sameness: case folded, and nothing but letters,
#| digits and spaces.
my sub same-words(Str $words --> Str) { $words.fc.subst(/<-[\w\s]>/, '', :g).subst(/\s+/, ' ', :g).trim }

#| A tool that looks something up, by its name: reading, fetching or searching.
my sub is-a-lookup(Str $tool --> Bool) {
    so $tool.lc ~~ / 'read' | 'fetch' | 'search' | 'grep' | 'glob' | 'view' /;
}

#| One run of this place as the report sees it.
class RunSeen is export {
    has Str $.id;
    has Str $.agent = '';
    has Str $.harness = '';
    has Str $.piece-of-work;     # the operation of its step, or the run itself
    has @.looked-up;             # each thing a lookup tool was pointed at, once
    has Bool $.shows-its-tools;  # did it record any tool call at all?
    has Str $.asked = '';        # what it stopped to ask a person, '' where it did not
    has @.corrections;           # what a person had to tell it, in their words
}

#| The runs of one place over so many days, and what repeats in them.
class RepeatsInAPlace is export {
    has IO::Path $.home;
    has Str $.place;
    has Int $.days = 90;
    has Int $.at-least = REPEATS-AT-LEAST;
    has @!runs;
    has Bool $!read = False;

    method runs(--> List) {
        self!read-the-runs unless $!read;
        @!runs.List;
    }

    method !read-the-runs {
        $!read = True;
        my %said = read-lines(outcomes-file($!home)).grep({ not self-judged($_) }).classify({ (.<runId> // '').Str });
        my $since = DateTime.now.utc.earlier(days => $!days).Str;
        for runs-applied($!home).values.grep({ (.<place> // '') eq $!place }).sort({ (.<at> // '').Str }) -> %applied {
            next if (%applied<at> // '').Str lt $since;
            @!runs.push(self!one-run-seen(%applied, @(%said{(%applied<runId> // '').Str} // [])));
        }
    }

    method !one-run-seen(%applied, @said --> RunSeen) {
        my $id = (%applied<runId> // '').Str;
        my $dir = $!home.add('runs').add($id);
        my $receipt = read-doc($dir.add('receipt.json')) // %();
        my @tool-calls = events-once($dir.add('events.jsonl')).grep({ (.<kind> // '') eq 'tool_call' });
        my @lookups = @tool-calls.grep({ is-a-lookup(((.<payload> // {})<tool> // '').Str) });
        my $operation = operation-of-a-step((($receipt<dossier> // {})<step> // '').Str);
        RunSeen.new(
            :$id,
            agent           => (%applied<agent> // '').Str,
            harness         => ((($receipt<harness> // {})<adapter>) // %applied<harness> // '').Str,
            piece-of-work   => ($operation ne '' ?? "operation $operation" !! "run $id"),
            looked-up       => @lookups.map({ ((.<payload> // {})<target> // '').Str }).grep(* ne '').unique,
            shows-its-tools => so @tool-calls,
            asked           => (($receipt<status> // '') eq 'blocked' ?? ($receipt<blockedOn> // '').Str !! ''),
            corrections     => @said.map({ |@(.<steers> // []) }).map(*.Str).grep(* ne '').unique,
        );
    }

    #| What was seen, and what could not be: for every figure's denominator.
    method coverage(--> Hash) {
        my @unseen = self.runs.grep({ not .shows-its-tools });
        %(
            runs              => self.runs.elems,
            piecesOfWork      => self.runs.map(*.piece-of-work).unique.elems,
            runsShowingTools  => self.runs.elems - @unseen.elems,
            runsShowingNoTools => %( @unseen.classify({ .harness || 'unknown' }).map({ .key => .value.elems }) ),
            notRecorded       => [ |REPEATS-NOT-RECORDED ],
        );
    }

    #| Each thing that repeats, the most widespread first; with those a
    #| person dismissed left out unless asked for.
    method suggestions(Bool :$dismissed-too = False --> List) {
        my @found = |self!looked-up-again, |self!asked-again, |self!corrected-again;
        my %dismissed = self.dismissed;
        @found = @found.grep({ not %dismissed{.<id>}:exists }) unless $dismissed-too;
        @found.sort({ -.<piecesOfWork>, .<signal>, .<what> }).List;
    }

    method suggestion(Str $id) { self.suggestions(:dismissed-too).first({ .<id> eq $id }) }

    method !looked-up-again(--> List) {
        my @seeing = self.runs.grep({ .shows-its-tools });
        self!what-repeats('looked-up-again', @seeing, { .looked-up }, { $_ });
    }

    method !asked-again(--> List) {
        self!what-repeats('asked-again', self.runs, { .asked ne '' ?? (.asked,) !! () }, &same-words);
    }

    method !corrected-again(--> List) {
        self!what-repeats('corrected-again', self.runs, { .corrections }, &same-words);
    }

    #| The things that turn up in REPEATS-AT-LEAST pieces of work, among
    #| the runs that could have shown them.  &those gives a run's things;
    #| &same says when two are the same thing.
    method !what-repeats(Str $signal, @runs, &those, &same --> List) {
        # each sighting: the thing as it was said, the key it is the same by, and the run
        my @sightings = @runs.map(-> $run {
            |those($run).List.map({ %( said => .Str, key => same(.Str), :$run ) })
        }).grep({ .<key> ne '' });
        my %by-key = @sightings.classify({ .<key> });
        my $of = @runs.map(*.piece-of-work).unique.elems;
        my @widespread = %by-key.keys.grep({ pieces-of-work-in(%by-key{$_}) >= $!at-least });
        @widespread.map({ self!as-a-suggestion($signal, $_, %by-key{$_}, $of) }).List;
    }

    method !as-a-suggestion(Str $signal, Str $key, @sightings, Int $of --> Hash) {
        my @run-ids = @sightings.map({ .<run>.id }).unique.sort;
        %(
            id             => suggestion-id($signal, $key),
            :$signal,
            what           => @sightings[0]<said>,
            piecesOfWork   => pieces-of-work-in(@sightings),
            ofPiecesOfWork => $of,
            runs           => @run-ids.elems,
            evidence       => [ |@run-ids ],
            heuristic      => True,
        );
    }

    # ---- what a person dismissed, kept in the place

    method !dismissed-file(--> IO::Path) { $!place.IO.add('.321').add('repeats').add('dismissed.json') }

    method dismissed(--> Hash) { (read-doc(self!dismissed-file) // %()).Hash }

    method dismiss(Str $id, Str :$by = '') {
        my %all = self.dismissed;
        %all{$id} = %( at => now-to-the-second(), :$by );
        my $file = self!dismissed-file;
        $file.parent.parent.mkdir unless $file.parent.parent.d;
        $file.parent.mkdir unless $file.parent.d;
        write-doc($file, %all);
    }

    method as-a-document(--> Hash) {
        %(
            schema      => SCHEMA-REPEATS,
            place       => $!place,
            days        => $!days,
            atLeast     => $!at-least,
            coverage    => self.coverage,
            suggestions => [ |self.suggestions ],
            dismissed   => [ |self.dismissed.keys.sort ],
        );
    }
}

#| A run's events, each once: one delivered twice has the same id.
my sub events-once(IO::Path $file --> List) {
    my %seen;
    read-lines($file).grep({ not %seen{ (.<eventId> // "{.<attempt> // 0}:{.<seq> // ''}").Str }++ }).List;
}

#| In how many pieces of work a thing was sighted.
my sub pieces-of-work-in(@sightings --> Int) { @sightings.map({ .<run>.piece-of-work }).unique.elems }

#| A suggestion's name: the same for the same thing every time it is asked.
my sub suggestion-id(Str $signal, Str $key --> Str) {
    digest-of("$signal\n$key").subst(/^ 'sha256:' /, '').substr(0, 8);
}
