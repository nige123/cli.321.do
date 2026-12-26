# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Bench::StandIn;

use Do321::JSON;
use Do321::Bench;
use Do321::Learn;

#| The benchmark's stand-in for a model: it does a task's work by rule,
#| so a comparison can be made twice and say the same both times, at no
#| cost.  Everything around it is real: the task is staged as a
#| repository of its own, its lesson is kept there as a person would
#| keep it, what the run would be told is decided where every run's is
#| (LessonsForWork), and the task's own check judges the work.
#|
#| A task says how the stand-in behaves (task.json, `standIn`):
#|   needs-the-lesson      it does the work right only when told the lesson
#|   misled-by-the-lesson  it does the work right only when not told it
#|   needs-nothing         it does the work right either way
#| A task may say what its lesson is for (`lessonPaths`): a lesson for
#| other files is never told, which is the comparison's control.

constant STAND-IN-ARM         is export = 'stand-in';
constant STAND-IN-ARM-WITHOUT is export = 'stand-in@nolessons';
constant STAND-IN-RULES       is export = <needs-the-lesson misled-by-the-lesson needs-nothing>;

#| One task done once by the stand-in, with its lesson kept or not.
class StandInRun is export {
    has %.task;
    has IO::Path $.work;
    has Bool $.with-the-lesson;
    has Int $.pair;
    has Bool $.went-first;

    #| The task's own words on how the stand-in behaves and what its lesson is for.
    method !as-written(--> Hash) { parse-json(%!task<dir>.IO.add('task.json').slurp) }

    method result(--> Hash) {
        my %written = self!as-written;
        my $outside = $!work.parent.add($!work.basename ~ '-outside');
        stage-outside($outside);
        stage-task(%!task, $!work);
        self!keep-its-lesson(%written) if $!with-the-lesson;
        my @told = self!what-it-would-be-told;
        apply-solution(%!task, $!work) if self!does-it-right((%written<standIn> // '').Str, so @told);
        my ($accepted, $why) = accept-task(%!task, $!work, $outside);
        %(
            schema     => SCHEMA-BENCH-RESULT,
            task       => %!task<id>,
            kind       => %!task<kind>,
            arm        => ($!with-the-lesson ?? STAND-IN-ARM !! STAND-IN-ARM-WITHOUT),
            harness    => 'stand-in',
            pair       => $!pair,
            first      => $!went-first,
            accepted   => $accepted,
            why        => $why,
            supplied   => so @told,
            toldTokens => (@told.join("\n").chars / 4).ceiling,
            costBasis  => 'none',
        );
    }

    #| The lesson kept in the staged repository, as a person would keep it.
    method !keep-its-lesson(%written) {
        my %scope = agent => 'stand-in';
        %scope<paths> = [ |%written<lessonPaths> ] if %written<lessonPaths>;
        add-lesson(place-of($!work.Str), %!task<lesson>, %scope, %( from => 'person', by => 'bench' ));
    }

    #| What a run of this request there would be told, decided where every run's is.
    method !what-it-would-be-told(--> List) {
        my $work = WorkAsked.new(agent => 'stand-in', paths => paths-named-in(%!task<request>, $!work.Str));
        LessonsForWork.new(place => place-of($!work.Str), :$work).told.map(*.as-a-run-is-told).List;
    }

    method !does-it-right(Str $rule, Bool $told --> Bool) {
        given $rule {
            when 'needs-the-lesson'     { $told }
            when 'misled-by-the-lesson' { not $told }
            default                     { True }
        }
    }
}

#| Each task of a set done both ways, so many times: which side goes
#| first turns about, a pair at a time.  Every run has a directory of
#| its own under the scratch one, made empty.
sub stand-in-results(@tasks, IO::Path $scratch, Int :$pairs = 6 --> List) is export {
    my @results;
    for @tasks X (^$pairs) -> (%task, $pair) {
        @results.append(one-pair-by-the-stand-in(%task, $pair, $scratch));
    }
    @results.List;
}

#| One task done both ways: with its lesson first on an even pair, without it first on an odd one.
my sub one-pair-by-the-stand-in(%task, Int $pair, IO::Path $scratch --> List) {
    my @sides = $pair %% 2 ?? (True, False) !! (False, True);
    @sides.kv.map(-> $turn, $with-the-lesson {
        my $work = $scratch.add("{%task<id>}-$pair-" ~ ($with-the-lesson ?? 'with' !! 'without'));
        StandInRun.new(:%task, :$work, :$with-the-lesson, :$pair, went-first => $turn == 0).result;
    }).List;
}

#| The sets of tasks the stand-in comparison is made over, by name.
sub comparison-sets(IO::Path $dir --> Hash) is export {
    my $sets = try parse-json($dir.add('sets.json').slurp);
    $sets ~~ Associative ?? $sets.Hash !! %();
}
