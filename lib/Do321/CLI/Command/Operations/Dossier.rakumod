# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Operations::Dossier;

#| `321 operations dossier`: what a step is told before it starts.

use Do321::Screen::Look;
use Do321::Operations;
use Do321::Operations::NeedToKnow;
use Do321::Operations::Dossier;
use Do321::CLI::Command::Operations::Answer;
use Do321::Settings;
use Do321::CLI::Command::Operations::Dossier::Words;
use Do321::CLI::Command::Operations::Words :alike;

#| What a run on a step would be told now, and why: need to know's
#| choice and the compiler's lines, without running anything.
sub dossier-cmd(Out $o, Str $place, @a --> Int) is export {
    my @named = take-every(@a, '--recall');
    my $budget = (take-opt(@a, '--budget') // DOSSIER-BUDGET).Int;
    my $where = @a.shift // do { my %c = current($place); %c<step> ?? "%c<operation>/%c<step>" !! Str };
    return $o.fail('operations dossier', SAY-WHICH-STEP, FOR-EXAMPLE, '321 operations dossier paydance/2')
        without $where;
    my %c = compile-dossier($place, $where, :@named, :$budget);
    return $o.fail('operations dossier', %c<error>, SEE-THE-OPERATIONS-HERE, '321 operations') if %c<error>;
    my %m = %c<manifest>;
    if $o.json { $o.doc(%( |%m, lines => %c<lines>, instruction => %c<instruction> )); return 0 }
    if $o.brief { $o.say(brief-line(.<why>, .<level>, .<tokens>, .<address>)) for @(%m<selected>); return 0 }
    my $s = %m<step>.subst('local/operation/', '');
    $o.say(header('operations dossier', %m<step>), '', row-lines('for', %m<objective>).join("\n"), '');
    if %m<selected> {
        $o.say(done-line($_)) for @(%m<selected>);
    }
    else { $o.say(NOTHING-EARLIER-BEARS-ON-IT-YET) }
    $o.say(in-flight-here(%m<inFlight>));
    $o.say(to-be-aware-of(%m<next>));
    $o.say('');
    say-what-the-dossier-weighed($o, %m);
    $o.say(next-text(RUN-IT-ON-THIS-STEP, "321 --step $s <agent> <request...>"));
    0;
}

#| One report the dossier keeps, and why.
my sub done-line($kept --> Str) {
    my $always = $kept<mandatory> ?? ALWAYS-KEPT !! '';
    my $why = $kept<why>.subst('-', ' ');
    kept-in-the-dossier(as-typed($kept<address>), $kept<level>, $kept<tokens>, $why, $always);
}

#| What the dossier left out, what went wrong, its size against its
#| budget, how long it took, and what it is never the one to tell.
my sub say-what-the-dossier-weighed(Out $o, %m) {
    $o.say(row-lines('left out', %m<omitted>.map({ "{as-typed(.<address>)}: {.<why>}" }).join('; ')).join("\n"))
        if %m<omitted>;
    $o.say(row-lines('problems', %m<problems>.join('; ')).join("\n")) if %m<problems>;
    my $size = its-size-against-its-budget(%m<tokens>, %m<budget>, %m<tokenBasis>, %m<considered>);
    $o.say(row-lines('size', $size).join("\n"));
    $o.say(row-lines('took', "{%m<compileMs>}ms").join("\n"));
    $o.say(row-lines('always', TOLD-WHOLE-BY-THE-RUNTIME).join("\n"), '');
}
