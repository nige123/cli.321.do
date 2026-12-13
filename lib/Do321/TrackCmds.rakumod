unit module Do321::TrackCmds;

use Do321::JSON;
use Do321::Look;
use Do321::Learn;
use Do321::RunDir;
use Do321::Tracks;
use Do321::Careometer;
use Do321::Handoff;

#| The words `321 tracks` and `321 trails`: the screens over Do321::Tracks.
#| The place is the repository the command is typed in; outside one there
#| are no tracks.  `--json` gives the document, `--brief` one record per
#| line; a single part of a trail (`#summary`) is printed alone, for the
#| program that asked for just that much.

constant EXIT-USAGE = 64;
constant EXIT-FOUND = 1;

my class Out {
    has $.w;
    has $.e;
    has Bool $.json;
    has Bool $.brief;
    method say(*@l) { $!w.say($_) for @l }
    method doc(%d) { $!w.say(encode-json-pretty(%d)) }
    method fail(Str $cmd, Str $m, Str $advice = '', Str $example = '' --> Int) {
        $!e.say("321 $cmd: $m");
        $!e.say(next-text($advice, $example)) if $advice ne '' && !$!brief;
        EXIT-USAGE;
    }
}

#| Pull `--name VALUE` out of the words; the rest stay in order.
my sub take-opt(@a, Str $flag --> Str) {
    my $i = @a.first(* eq $flag, :k) // return Str;
    my $v = @a[$i + 1] // '';
    @a.splice($i, 2);
    $v;
}

my sub steps-word(Int $n --> Str) { many-of($n, 'step') }

sub tracks-command($env, Str $place, @args, Bool :$json = False, Bool :$brief = False --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! 'list';
    return $o.fail('tracks', "it is list, new, step, use, show or horizon, not '$sub'", 'see what each does', '321 help tracks')
        unless $sub eq any(<list new step use show horizon>);
    return $o.fail('tracks', 'a track lives in a repository, and this directory is in none',
        'work from inside the repository, or name it', '321 --workspace <repo> tracks') if $place eq '' && $sub ne 'list';
    given $sub {
        when 'list' { list-tracks($o, $place) }
        when 'new'  { new-track-cmd($o, $place, @a) }
        when 'step' { new-step-cmd($o, $place, @a) }
        when 'use'  { use-cmd($o, $place, @a) }
        when 'show' { show-cmd($o, $place, @a) }
        when 'horizon' { horizon-cmd($o, $place, @a) }
    }
}

#| What a run on a step would be told now, and why: the Careometer's
#| choice and the compiler's lines, without running anything.
my sub horizon-cmd(Out $o, Str $place, @a --> Int) {
    my @named;
    while (my $r = take-opt(@a, '--recall')).defined { @named.push($r) }
    my $budget = (take-opt(@a, '--budget') // DEFAULT-BUDGET).Int;
    my $where = @a.shift // do { my %c = current($place); %c<step> ?? "%c<track>/%c<step>" !! Str };
    return $o.fail('tracks horizon', 'say which step', 'for example', '321 tracks horizon paydance/2') without $where;
    my %c = compile-handoff($place, $where, :@named, :$budget);
    return $o.fail('tracks horizon', %c<error>, 'see the tracks here', '321 tracks') if %c<error>;
    my %m = %c<manifest>;
    if $o.json { $o.doc(%( |%m, lines => %c<lines>, instruction => %c<instruction> )); return 0 }
    if $o.brief { $o.say(brief-line(.<why>, .<level>, .<tokens>, .<address>)) for @(%m<selected>); return 0 }
    my $s = %m<step>.subst('local/track/', '');
    $o.say(header('tracks horizon', %m<step>), '', row-lines('for', %m<objective>).join("\n"), '');
    if %m<selected> {
        $o.say("  DONE  {.<address>.subst('local/track/', '')}  {.<level>}, {.<tokens>} tokens: {.<why>.subst('-', ' ')}" ~ (.<mandatory> ?? ', always kept' !! '')) for @(%m<selected>);
    }
    else { $o.say('  DONE  nothing earlier work left bears on it yet') }
    $o.say("  NOW   {many-of(%m<inFlight>, 'other action')} in flight here");
    $o.say("  NEXT  {many-of(%m<next>, 'thing')} to be aware of, not to do");
    $o.say('');
    $o.say(row-lines('left out', %m<omitted>.map({ "{.<address>.subst('local/track/', '')}: {.<why>}" }).join('; ')).join("\n")) if %m<omitted>;
    $o.say(row-lines('problems', %m<problems>.join('; ')).join("\n")) if %m<problems>;
    $o.say(row-lines('size', "about {%m<tokens>} tokens of a budget of {%m<budget>} ({%m<tokenBasis>}), from {many-of(%m<considered>, 'trail')} considered").join("\n"));
    $o.say(row-lines('took', "{%m<compileMs>}ms").join("\n"));
    $o.say(row-lines('always', 'the project\'s IZ4, the done conditions and the authority are told whole by the runtime, never by this').join("\n"), '');
    $o.say(next-text('run it on this step', "321 --step $s <agent> <request...>"));
    0;
}

my sub list-tracks(Out $o, Str $place --> Int) {
    my @t = tracks($place);
    my %cur = current($place);
    my @rows = @t.map(-> %t {
        my @s = steps($place, %t<name>);
        my @tr = @s.map({ |trails($place, %t<name>, .<n>) });
        %( address => %t<address>, kind => %t<kind>, title => %t<title> // '', steps => @s.elems, trails => @tr.elems,
           latest => (@tr ?? @tr.max(*<recorded>)<headline> !! '') );
    });
    if $o.json { $o.doc(%( schema => '321-tracks/1', place => ($place || Nil), current => (%cur<track> ?? track-address(%cur<track>) !! Nil), tracks => @rows )); return 0 }
    if $o.brief { $o.say(brief-line(.<address>, .<kind>, .<steps>, .<trails>, .<latest>)) for @rows; return 0 }
    if $place eq '' {
        $o.say(header('tracks', 'no repository here'), '',
            'A track is kept in the repository its work is done in, under .321/tracks. This directory is in none.', '',
            next-text('see a repository\'s tracks', '321 --workspace <repo> tracks'));
        return 0;
    }
    unless @rows {
        $o.say(header('tracks', "none yet in {place-name($place)}"), '',
            'A track is what agent work here set out to do, step by step. Each action leaves a trail on its step,',
            'so later work starts knowing what earlier work found.', '',
            next-text('start one', '321 tracks new NAME --title "what it is for"'));
        return 0;
    }
    $o.say(header('tracks', "{@rows.elems} in {place-name($place)}"), '');
    my $w = @rows.map(*<address>.chars).max;
    for @rows -> %r {
        $o.say(sprintf("  %-{$w}s  %-8s  %-9s %-10s %s", %r<address>, %r<kind>, steps-word(%r<steps>), many-of(%r<trails>, 'trail'), %r<latest> || %r<title>));
    }
    $o.say('');
    $o.say(row-lines('in use', track-address(%cur<track>) ~ (%cur<step> ?? "/%cur<step>" !! '')).join("\n"), '') if %cur<track>;
    $o.say(next-text('see a track\'s steps', "321 tracks show {@rows[0]<address>.subst('local/track/', '')}"));
    0;
}

my sub new-track-cmd(Out $o, Str $place, @a --> Int) {
    my $title = take-opt(@a, '--title') // '';
    my $agent = take-opt(@a, '--personal');
    my $name = @a.shift // return $o.fail('tracks new', 'a track needs a name', 'name it', '321 tracks new paydance --title "invoice validation"');
    my %t = (try new-track($place, $name, :$title, kind => ($agent.defined ?? 'personal' !! 'work'), agent => $agent // '')) // return $o.fail('tracks new', ~$!.message);
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(%t<address>); return 0 }
    $o.say(header('tracks new', %t<address>), '',
        "{glyph('yes')} Started {%t<address>}" ~ (%t<kind> eq 'personal' ?? ", {%t<agent>}'s own track" !! '') ~ '. Its name is its address for life.', '',
        next-text('give it a first step', "321 tracks step $name \"what this step is for\""));
    0;
}

my sub new-step-cmd(Out $o, Str $place, @a --> Int) {
    my $after = take-opt(@a, '--after');
    my $where = @a.shift // return $o.fail('tracks step', 'say which track, and what the step is for', 'for example', '321 tracks step paydance "find why duplicates get through"');
    my $objective = @a.join(' ');
    my %r = resolve($place, $where);
    return $o.fail('tracks step', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
    return $o.fail('tracks step', "%r<address> is a %r<kind>; a step is added to a track") unless %r<kind> eq 'track';
    my %s = (try new-step($place, %r<track><name>, $objective, |($after ?? (after => $after.split(',')) !! ()))) // return $o.fail('tracks step', ~$!.message);
    if $o.json { $o.doc(%s); return 0 }
    if $o.brief { $o.say(%s<address>); return 0 }
    $o.say(header('tracks step', %s<address>), '', "{glyph('yes')} %s<objective>", '',
        next-text('leave a trail on it from a run that ended', "321 trails record RUN --step {%r<track><name>}/%s<n>"));
    0;
}

my sub use-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('tracks use', 'say which track or step', 'for example', '321 tracks use paydance/2');
    my %r = resolve($place, $where, current => %());
    return $o.fail('tracks use', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
    return $o.fail('tracks use', "%r<address> is a trail; a track or a step is put in use") if %r<kind> eq 'trail';
    set-current($place, %r<track><name>, %r<step> ?? %r<step><n>.Int !! 0);
    if $o.brief || $o.json { $o.say(%r<address>); return 0 }
    my $rel = %r<kind> eq 'step' ?? 'A trail on it' !! 'A step on it';
    $o.say(header('tracks use', %r<address>), '', "{glyph('yes')} In use: %r<address>. $rel is now just its number.", '',
        next-text('see it', '321 tracks show ' ~ %r<address>.subst('local/track/', '')));
    0;
}

my sub show-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // do { my %c = current($place); %c<track> ?? %c<track> ~ (%c<step> ?? "/%c<step>" !! '') !! Str };
    return $o.fail('tracks show', 'say which track or step', 'see the tracks here', '321 tracks') without $where;
    my %r = resolve($place, $where);
    return $o.fail('tracks show', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
    return show-trail($o, $place, %r) if %r<kind> eq 'trail';
    my $name = %r<track><name>;
    if %r<kind> eq 'track' {
        my @s = steps($place, $name).map(-> %s { my @t = trails($place, $name, %s<n>); %( |%s, trails => @t.elems, latest => (@t ?? @t[*-1]<headline> !! '') ) });
        if $o.json { $o.doc(%( |%r<track>, steps => @s )); return 0 }
        if $o.brief { $o.say(brief-line(.<address>, .<trails>, .<objective>, .<latest>)) for @s; return 0 }
        $o.say(header('tracks show', %r<address>), '');
        $o.say(row-lines('title', %r<track><title>).join("\n")) if %r<track><title>;
        $o.say(row-lines('kind', %r<track><kind> ~ (%r<track><agent> ?? ", %r<track><agent>'s own" !! '')).join("\n"));
        $o.say(row-lines('since', %r<track><created>).join("\n"));
        $o.say('');
        if @s {
            $o.say(sprintf("  %-4s %-10s %s", "%s<n>", many-of(%s<trails>, 'trail'), %s<objective>)) for @s;
            $o.say('');
            $o.say(next-text('see what a step left', "321 tracks show $name/{@s[*-1]<n>}"));
        }
        else { $o.say('  no steps yet', '', next-text('give it one', "321 tracks step $name \"what this step is for\"")) }
        return 0;
    }
    my @t = trails($place, $name, %r<step><n>);
    if $o.json { $o.doc(%( |%r<step>, trails => @t.map({ %( address => .<address>, status => .<status>, headline => .<headline>, recorded => .<recorded> ) }) )); return 0 }
    if $o.brief { $o.say(brief-line(.<address>, .<status>, .<headline>)) for @t; return 0 }
    $o.say(header('tracks show', %r<address>), '', row-lines('for', %r<step><objective>).join("\n"));
    $o.say(row-lines('after', %r<step><after>.map({ "$name/$_" }).join(', ')).join("\n")) if %r<step><after>;
    $o.say('');
    if @t {
        $o.say(sprintf("  %-4s %s %s", .<seq>, status-glyph(.<status>), .<headline>)) for @t;
        $o.say('', next-text('read a trail', "321 trails show $name/{%r<step><n>}/{@t[*-1]<seq>}"));
    }
    else { $o.say('  no trails yet', '', next-text('leave one from a run that ended', "321 trails record RUN --step $name/{%r<step><n>}")) }
    0;
}

# ------------------------------------------------------------------- trails

sub trails-command($env, Str $place, IO::Path $home, @args, Bool :$json = False, Bool :$brief = False --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! '';
    return $o.fail('trails', "it is show, record, add, find, related or check, not '$sub'", 'see what each does', '321 help trails')
        unless $sub eq any(<show record add find related check>);
    return $o.fail('trails', 'a trail is kept in a repository, and this directory is in none',
        'work from inside the repository, or name it', "321 --workspace <repo> trails $sub") if $place eq '';
    given $sub {
        when 'show' {
            my $where = @a.shift // return $o.fail('trails show', 'say which trail', 'for example', '321 trails show paydance/2/1');
            my %r = resolve($place, $where);
            return $o.fail('trails show', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
            return $o.fail('trails show', "%r<address> is a %r<kind>, not a trail", 'see it', "321 tracks show $where") unless %r<kind> eq 'trail';
            show-trail($o, $place, %r);
        }
        when 'record' { record-cmd($o, $place, $home, @a) }
        when 'add'    { add-cmd($o, $place, $env, @a) }
        when 'find'   { find-cmd($o, $place, @a) }
        when 'related' { related-cmd($o, $place, @a) }
        when 'check'  { check-cmd($o, $place) }
    }
}

my sub show-trail(Out $o, Str $place, %r --> Int) {
    my %t = %r<trail>;
    if %r<part> {
        my $v = trail-part($place, %t, %r<part>);
        return $o.fail('trails show', "%r<address> has no %r<part>") without $v;
        if $v ~~ Associative | Positional { $o.doc($v ~~ Associative ?? %$v !! %( items => @$v )) }
        else { $o.w.print($v ~ ($v.ends-with("\n") ?? '' !! "\n")) }
        return 0;
    }
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(brief-line(%t<address>, %t<status>, %t<headline>)); return 0 }
    my $who = %t<by><kind> eq 'unstated' ?? 'whoever wrote it did not say' !! "%t<by><kind>" ~ (%t<by><name> ?? " %t<by><name>" !! '');
    $o.say(header('trails show', %t<address>), '', "{status-glyph(%t<status>)} %t<headline>", '');
    $o.say(row-lines('written by', "$who, %t<recorded>").join("\n"));
    $o.say(row-lines('asked', %t<intention><objective>).join("\n")) if %t<intention> && %t<intention><objective>;
    $o.say(row-lines('run', "%t<run><runId>, receipt {%t<run><receiptDigest>.substr(0, 19)}").join("\n")) if %t<run> && %t<run><runId>;
    $o.say('', wrap-at(%t<summary>, 76).map({ "  $_" })) if %t<summary> ne '' && %t<summary> ne %t<headline>;
    my @chunks = ('found', %t<findings>.map({ "$_<text> ($_<basis>)" })), ('decided', %t<decisions>), ('open', %t<unresolved>),
                 ('touches', %t<affects>), ('next', %t<next>), ('suggests', %t<suggestedLessons>.map({ "$_ (a suggestion; a person makes it a lesson)" })),
                 ('links', %t<links>.map({ "$_<rel> $_<address>" }));
    for @chunks -> ($label, @items) {
        next unless @items;
        $o.say('');
        $o.say(row-lines($label, @items[0]).join("\n"));
        $o.say(row-lines('', $_).join("\n")) for @items[1..*];
    }
    $o.say('', 'what a trail says is its writer\'s word, kept as written; it grants nothing', '',
        next-text('read one part, as little as you need', "321 trails show {%t<address>.subst('local/track/', '')}#summary"));
    0;
}

my sub publish(Out $o, Str $place, Str $cmd, Str $step-addr, %in --> Int) {
    my %r = resolve($place, $step-addr);
    return $o.fail($cmd, %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
    return $o.fail($cmd, "%r<address> is a %r<kind>; a trail goes on a step", 'name the step', "321 $cmd ... --step {%r<address>.subst('local/track/', '')}/1") unless %r<kind> eq 'step';
    my %t = (try add-trail($place, %r<track><name>, %r<step><n>.Int, %in)) // return $o.fail($cmd, ~$!.message);
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(%t<address>); return 0 }
    $o.say(header($cmd, %t<address>), '', "{glyph('yes')} Left a trail: %t<headline>", '',
        next-text('read it', "321 trails show {%t<address>.subst('local/track/', '')}"));
    0;
}

my sub step-or-current(Out $o, Str $place, @a --> Str) {
    take-opt(@a, '--step') // do { my %c = current($place); %c<step> ?? "%c<track>/%c<step>" !! Str };
}

my sub record-cmd(Out $o, Str $place, IO::Path $home, @a --> Int) {
    my $step = step-or-current($o, $place, @a);
    my $name = @a.shift // return $o.fail('trails record', 'say which run', 'for example', '321 trails record 01M9Q9MQ --step paydance/2');
    return $o.fail('trails record', 'say which step the trail goes on', 'name it', "321 trails record $name --step TRACK/STEP") without $step;
    my ($r, $err) = find-run($name, $home);
    return $o.fail('trails record', $err, 'see the runs there are', '321 status') without $r;
    my %in = trail-from-run($r);
    return $o.fail('trails record', %in<error>, 'see where it is', "321 status $name") if %in<error>;
    publish($o, $place, 'trails record', $step, %in);
}

my sub read-all($in --> Str) {
    my @l;
    while $in.next -> $l { @l.push($l) }
    @l.join("\n");
}

my sub add-cmd(Out $o, Str $place, $env, @a --> Int) {
    my $step = step-or-current($o, $place, @a);
    my $src = @a.shift // return $o.fail('trails add', 'give the trail as a JSON file, or - to read it', 'for example', '321 trails add trail.json --step paydance/2');
    return $o.fail('trails add', 'say which step the trail goes on', 'name it', "321 trails add $src --step TRACK/STEP") without $step;
    return $o.fail('trails add', "no file $src") unless $src eq '-' || $src.IO.f;
    my $text = $src eq '-' ?? read-all($env.stdin) !! $src.IO.slurp;
    my $doc = try parse-json($text);
    return $o.fail('trails add', 'a trail is a JSON object: headline, summary, findings, decisions, unresolved, next, links') unless $doc ~~ Associative;
    publish($o, $place, 'trails add', $step, %$doc);
}

my sub find-cmd(Out $o, Str $place, @a --> Int) {
    my $words = @a.join(' ');
    return $o.fail('trails find', 'say what to look for', 'for example', '321 trails find duplicate invoice') if $words.trim eq '';
    my $t0 = now;
    my @f = find-trails($place, $words);
    my $ms = ((now - $t0) * 1000).round;
    if $o.json { $o.doc(%( schema => '321-trails-found/1', words => $words, trails => @f.map({ %( address => .<address>, status => .<status>, headline => .<headline> ) }) )); return @f ?? 0 !! EXIT-FOUND }
    if $o.brief { $o.say(brief-line(.<address>, .<status>, .<headline>)) for @f; return @f ?? 0 !! EXIT-FOUND }
    $o.say(header('trails find', @f ?? many-of(@f.elems, 'trail') ~ " say \"$words\"" !! "none say \"$words\""), '');
    $o.say(sprintf("  %s %s  %s", status-glyph(.<status>), .<address>.subst('local/track/', ''), .<headline>)) for @f;
    $o.say('') if @f;
    $o.say(row-lines('searched', "{many-of(all-trails($place).elems, 'trail')} in {place-name($place)}, {$ms}ms").join("\n"), '');
    $o.say(@f ?? next-text('read the first', "321 trails show {@f[0]<address>.subst('local/track/', '')}") !! next-text('try fewer words', "321 trails find {$words.words[0]}"));
    @f ?? 0 !! EXIT-FOUND;
}

my sub related-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('trails related', 'say which trail', 'for example', '321 trails related paydance/1/1');
    my %r = resolve($place, $where);
    return $o.fail('trails related', %r<error>) if %r<error>;
    return $o.fail('trails related', "%r<address> is a %r<kind>, not a trail") unless %r<kind> eq 'trail';
    my @rel = related($place, %r<trail>);
    if $o.json { $o.doc(%( schema => '321-trails-related/1', trail => %r<address>, related => @rel.map({ %( way => .<way>, rel => .<rel>, address => .<trail><address>, headline => .<trail><headline> // Nil, missing => so .<trail><missing> ) }) )); return 0 }
    if $o.brief { $o.say(brief-line(.<way>, .<rel>, .<trail><address>, .<trail><headline> // '')) for @rel; return 0 }
    $o.say(header('trails related', %r<address>), '', "  %r<trail><headline>", '');
    unless @rel { $o.say('  no trail links to it, and it links to none', ''); return 0 }
    for @rel -> %x {
        my $a = %x<trail><address>.subst('local/track/', '');
        $o.say(%x<way> eq 'to' ?? "  it %x<rel>  $a  {%x<trail><headline> // '(not here)'}" !! "  $a %x<rel> it  %x<trail><headline>");
    }
    $o.say('', next-text('read one', "321 trails show {@rel[0]<trail><address>.subst('local/track/', '')}"));
    0;
}

my sub check-cmd(Out $o, Str $place --> Int) {
    my @f = check-tracks($place);
    my $n = all-trails($place).elems;
    if $o.json { $o.doc(%( schema => '321-trails-check/1', trails => $n, found => @f )); return @f ?? EXIT-FOUND !! 0 }
    if $o.brief { $o.say(@f ?? "found\t$_" !! ()) for @f; $o.say("intact\t$n") unless @f; return @f ?? EXIT-FOUND !! 0 }
    $o.say(header('trails check', place-name($place)), '');
    if @f {
        $o.say("  {glyph('no')} $_") for @f;
        $o.say('', 'nothing was changed: a trail is never rewritten, and what to do with these is yours to decide');
        return EXIT-FOUND;
    }
    $o.say(all-well('intact', "{many-of($n, 'trail')}, each where its address says, every link and handoff as written."));
    0;
}
