# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Value::Repeats;

#| `321 value repeats`: what keeps being done again in this repository.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Settings;
use Do321::Learn::Place;
use Do321::Learn::Repeats;
use Do321::CLI::Env;
use Do321::CLI::Learnt;
use Do321::Words;

#| What to try for each thing that repeats: an experiment, never a change made.
my sub what-to-try(Str $signal --> Str) {
    given $signal {
        when 'looked-up-again' { phrase('value.repeats.try.name-it-in-the-dossier') }
        when 'asked-again'     { phrase('value.repeats.try.keep-the-decision-where-it-is-found') }
        default                { phrase('value.repeats.try.offer-it-as-a-lesson') }
    }
}

my sub signal-in-words(Str $signal --> Str) {
    given $signal {
        when 'looked-up-again' { phrase('value.repeats.looked-up-again') }
        when 'asked-again'     { phrase('value.repeats.asked-again') }
        default                { phrase('value.repeats.corrected-again') }
    }
}

#| `321 value repeats`, asked once.
my class RepeatsAsked {
    has Env $.env;
    has Global $.g;
    has RepeatsInAPlace $.repeats;
    has Bool $.json;

    method !say(@lines) { learn-say($!env, @lines) }

    method answer(@words --> Int) {
        given (@words[0] // '') {
            when ''        { self.list-them }
            when 'show'    { self.with-the-one-named(@words[1] // '', { self.show-one($_) }) }
            when 'dismiss' { self.with-the-one-named(@words[1] // '', { self.dismiss-one($_) }) }
            default        { self.not-a-word-it-takes(@words[0]) }
        }
    }

    method not-a-word-it-takes(Str $word --> Int) {
        usage-error($!env, 'value', phrase('value.repeats.not-a-repeats-word', :$word));
    }

    method with-the-one-named(Str $id, &then --> Int) {
        return usage-error($!env, 'value', phrase('value.repeats.say-which-one')) if $id eq '';
        my $found = $!repeats.suggestion($id);
        without $found {
            $!env.stderr.say('321 value repeats: ' ~ phrase('value.repeats.none-is-called', :$id));
            $!env.stderr.say(next-text(phrase('value.repeats.see-what-repeats'), '321 value repeats'));
            return EXIT-USAGE;
        }
        then($found.Hash);
    }

    method list-them(--> Int) {
        my @found = $!repeats.suggestions;
        if $!json { $!env.stdout.say(encode-json($!repeats.as-a-document)); return 0 }
        if $!g.brief {
            $!env.stdout.say(brief-line(.<id>, .<signal>, .<piecesOfWork>, .<ofPiecesOfWork>, .<what>)) for @found;
            return 0;
        }
        my @lines = header('value repeats', self.summary(@found)), '', |self.rows-on-what-was-seen, '';
        @lines.append(row-lines(.<id>, self.in-a-line($_))) for @found;
        @lines.push(phrase('value.repeats.nothing-repeats', at-least => $!repeats.at-least)) unless @found;
        @lines.append('', |self.what-next(@found));
        self!say(@lines);
        0;
    }

    method summary(@found --> Str) {
        phrase('value.repeats.so-many-keep-being-done-again',
            n     => @found.elems,
            place => place-name($!repeats.place),
        );
    }

    #| What the figures rest on: the runs seen, and what could not be.
    method rows-on-what-was-seen(--> List) {
        my %c = $!repeats.coverage;
        my @unseen = %c<runsShowingNoTools>.sort(*.key).map({
            phrase('value.repeats.runs-showed-no-tools', runs => .value, harness => .key)
        });
        (
            |row-lines('seen:', phrase('value.repeats.what-was-seen',
                runs    => %c<runs>,
                pieces  => %c<piecesOfWork>,
                days    => $!repeats.days,
                showing => %c<runsShowingTools>,
            )),
            |row-lines('not seen:', (|@unseen, phrase('value.repeats.what-no-run-records')).join('; ')),
            |row-lines('mind:', phrase('value.repeats.a-heuristic', at-least => $!repeats.at-least)),
        );
    }

    method in-a-line(%found --> Str) {
        phrase('value.repeats.one-in-a-line',
            signal => signal-in-words(%found<signal>),
            what   => %found<what>,
            pieces => %found<piecesOfWork>,
            of     => %found<ofPiecesOfWork>,
            try    => what-to-try(%found<signal>),
        );
    }

    method what-next(@found --> List) {
        return (next-text(phrase('value.repeats.see-what-the-work-cost'), '321 value --here'),) unless @found;
        (next-text(phrase('value.repeats.see-the-runs-behind-one'), "321 value repeats show {@found[0]<id>}"),);
    }

    method show-one(%found --> Int) {
        if $!json { $!env.stdout.say(encode-json(%found)); return 0 }
        if $!g.brief { $!env.stdout.say($_) for @(%found<evidence>); return 0 }
        self!say([header('value repeats show', %found<id>), '',
            |row-lines('what:', signal-in-words(%found<signal>) ~ ': ' ~ %found<what>),
            |row-lines('seen in:', self.how-widely(%found)),
            |row-lines('runs:', @(%found<evidence>).join(', ')),
            |row-lines('try:', what-to-try(%found<signal>)),
            |row-lines('mind:', phrase('value.repeats.nothing-is-changed')),
            |row-lines('put aside:', "321 value repeats dismiss {%found<id>}"), '',
            next-text(phrase('value.repeats.read-one-of-the-runs'), "321 show {%found<evidence>[0]}")]);
        0;
    }

    method how-widely(%found --> Str) {
        phrase('value.repeats.seen-in',
            pieces => %found<piecesOfWork>,
            of     => %found<ofPiecesOfWork>,
            runs   => %found<runs>,
        );
    }

    method dismiss-one(%found --> Int) {
        $!repeats.dismiss(%found<id>, by => who-am-i());
        if $!json { $!env.stdout.say(encode-json(%( id => %found<id>, dismissed => True ))); return 0 }
        if $!g.brief { $!env.stdout.say(brief-line(%found<id>, 'dismissed')); return 0 }
        self!say([header('value repeats dismiss', %found<id>), '',
            |row-lines('dismissed:', signal-in-words(%found<signal>) ~ ': ' ~ %found<what>),
            |row-lines('kept in:', '.321/repeats/dismissed.json'), '',
            next-text(phrase('value.repeats.see-what-repeats'), '321 value repeats')]);
        0;
    }
}

#| The next word as a whole number above nothing, or Nil.
my sub a-number(@rest) {
    my $word = (@rest.shift // '').Str;
    $word ~~ / ^ \d+ $ / && $word.Int > 0 ?? $word.Int !! Nil;
}

my sub not-a-number(Env $env --> Int) { usage-error($env, 'value', phrase('value.repeats.takes-a-number')) }

#| `321 value repeats [--days N] [--at-least N] [show ID | dismiss ID]`
sub cmd-value-repeats(Env $env, Global $g, @args --> Int) is export {
    my $place = place-here($g);
    return no-place($env, phrase('value.repeats.it-is-of-a-repository'), 'value repeats') if $place eq '';
    my ($days, $at-least) = 90, REPEATS-AT-LEAST;
    my $json = $g.json-out;
    my @words;
    my @rest = @args;
    while @rest {
        given @rest.shift {
            when '--json'     { $json = True }
            when '--brief'    { $g.brief = True }
            when '--plain'    { }
            when '--days'     { $days = a-number(@rest) // return not-a-number($env) }
            when '--at-least' { $at-least = a-number(@rest) // return not-a-number($env) }
            default           { @words.push($_) }
        }
    }
    my $repeats = RepeatsInAPlace.new(home => home-of($env), :$place, :$days, :$at-least);
    RepeatsAsked.new(:$env, :$g, :$repeats, :$json).answer(@words);
}
