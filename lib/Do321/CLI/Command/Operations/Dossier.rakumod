unit module Do321::CLI::Command::Operations::Dossier;

#| `321 operations dossier`: what a step is told before it starts.

use Do321::Screen::Look;
use Do321::Operations;
use Do321::Operations::NeedToKnow;
use Do321::Operations::Dossier;
use Do321::CLI::Command::Operations::Answer;
use Do321::Settings;

#| What a run on a step would be told now, and why: need to know's
#| choice and the compiler's lines, without running anything.
sub dossier-cmd(Out $o, Str $place, @a --> Int) is export {
    my @named = take-every(@a, '--recall');
    my $budget = (take-opt(@a, '--budget') // DOSSIER-BUDGET).Int;
    my $where = @a.shift // do { my %c = current($place); %c<step> ?? "%c<operation>/%c<step>" !! Str };
    return $o.fail('operations dossier', 'say which step', 'for example', '321 operations dossier paydance/2')
        without $where;
    my %c = compile-dossier($place, $where, :@named, :$budget);
    return $o.fail('operations dossier', %c<error>, 'see the operations here', '321 operations') if %c<error>;
    my %m = %c<manifest>;
    if $o.json { $o.doc(%( |%m, lines => %c<lines>, instruction => %c<instruction> )); return 0 }
    if $o.brief { $o.say(brief-line(.<why>, .<level>, .<tokens>, .<address>)) for @(%m<selected>); return 0 }
    my $s = %m<step>.subst('local/operation/', '');
    $o.say(header('operations dossier', %m<step>), '', row-lines('for', %m<objective>).join("\n"), '');
    if %m<selected> {
        $o.say(done-line($_)) for @(%m<selected>);
    }
    else { $o.say('  DONE  nothing earlier work left bears on it yet') }
    $o.say("  NOW   {many-of(%m<inFlight>, 'other action')} in flight here");
    $o.say("  NEXT  {many-of(%m<next>, 'thing')} to be aware of, not to do");
    $o.say('');
    say-what-the-dossier-weighed($o, %m);
    $o.say(next-text('run it on this step', "321 --step $s <agent> <request...>"));
    0;
}

#| One report the dossier keeps, and why.
my sub done-line($kept --> Str) {
    my $always = $kept<mandatory> ?? ', always kept' !! '';
    my $why = $kept<why>.subst('-', ' ');
    "  DONE  {as-typed($kept<address>)}  {$kept<level>}, {$kept<tokens>} tokens: $why" ~ $always;
}

#| What the dossier left out, what went wrong, its size against its
#| budget, how long it took, and what it is never the one to tell.
my sub say-what-the-dossier-weighed(Out $o, %m) {
    $o.say(row-lines('left out', %m<omitted>.map({ "{as-typed(.<address>)}: {.<why>}" }).join('; ')).join("\n"))
        if %m<omitted>;
    $o.say(row-lines('problems', %m<problems>.join('; ')).join("\n")) if %m<problems>;
    my $size = "about {%m<tokens>} tokens of a budget of {%m<budget>} ({%m<tokenBasis>}), "
        ~ "from {many-of(%m<considered>, 'report')} considered";
    $o.say(row-lines('size', $size).join("\n"));
    $o.say(row-lines('took', "{%m<compileMs>}ms").join("\n"));
    my $always = 'the project\'s IZ4, the done conditions and the authority are told whole by the runtime, '
        ~ 'never by this';
    $o.say(row-lines('always', $always).join("\n"), '');
}
