# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Registry;

#| `321 registry` and `321 record`.

use Do321::JSON;
use Do321::Controller::Exercised;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Registry;
use Do321::Learn::Record;
use Do321::Learn::Value;
use Do321::CLI::Env;
use Do321::CLI::Learnt;
use Do321::CLI::Command::Registry::Words;
use Do321::Words;

sub age-text(Str $iso --> Str) is export {
    my $t = try DateTime.new($iso);
    return phrase('registry.command.it-never-happened') without $t;
    my $s = (now - $t.Instant).Int max 0;
    return phrase('registry.command.it-happened-just-now') if $s < 120;
    return phrase('registry.command.so-many-minutes-ago', minutes => $s div 60) if $s < 7200;
    return phrase('registry.command.so-many-hours-ago', hours => $s div 3600) if $s < 172800;
    phrase('registry.command.so-many-days-ago', days => $s div 86400);
}

#| `321 registry`, asked once, with a method for each thing it can be asked.
my class RegistryCommand {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has @.a;                 # the words after the command
    has Bool $.json;
    has $!w;

    submethod TWEAK { $!w = $!env.stdout }

    method answer(Str $sub --> Int) {
        given $sub {
            when 'use'             { self.use-another }
            when 'token'           { self.take-a-token }
            when 'sync' | 'status' { self.read-or-say-where-it-stands($sub) }
            default {
                return usage-error($!env,
                    'registry', phrase('registry.command.it-is-sync-token-or-use-not', word => $sub))
            }
        }
    }

    method use-another(--> Int) {
        if @!a < 2 or not (@!a[1] ~~ / ^ [ 'https://' | 'http://' | 'file://' ] /) {
            return usage-error($!env, 'registry', phrase('registry.command.say-which-registry'));
        }
        set-registry-url($!home, @!a[1]);
        if $!json { $!w.say(encode-json(%( url => registry-url($!home) ))); return 0 }
        if $!g.brief { $!w.say(brief-line('registry', registry-url($!home))); return 0 }
        learn-say($!env, [header('registry use', registry-url($!home)), '',
            |row-lines('registry:', registry-url($!home)),
            |row-lines('copy:', phrase('registry.command.the-copy-is-of-the-one-it-was-read-from')), '',
            next-text(phrase('registry.command.read-the-registry-now'), '321 registry sync')]);
        return 0;
    }

    method take-a-token(--> Int) {
        my $t = ($!env.stdin.next // '').trim;
        set-registry-token($!home, $t);
        if $!json { $!w.say(encode-json(%( token => ($t ne '' ?? 'set' !! 'removed') ))); return 0 }
        if $!g.brief { $!w.say(brief-line('token', $t ne '' ?? 'set' !! 'removed')); return 0 }
        my $kept = $t ne ''
            ?? phrase('registry.command.the-token-is-kept-and-never-shown')
            !! phrase('registry.command.no-token-so-read-as-anyone');
        learn-say($!env, [header('registry token', $t ne '' ?? 'set' !! 'removed'), '',
            |row-lines('token:', $kept), '',
            next-text(phrase('registry.command.read-what-it-lets-you-see'), '321 registry sync')]);
        return 0;
    }

    #| sync reads the registry, and sends what this person shares; status
    #| says what the copy here was when it was last read.
    method read-or-say-where-it-stands(Str $sub --> Int) {
        my %s = try { $sub eq 'sync' ?? registry-sync($!home) !! registry-state($!home) } // %();
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
        my $failed = $sub eq 'sync' && (%s<error> // '') ne '';
        my $told = '';
        if $sub eq 'sync' and not $failed and sharing-on($!home) {
            $told = self.send-the-reports;
            %s<reports> = $told;
        }
        if $!json { $!w.say(encode-json(%( url => registry-url($!home), |%s ))); return $failed ?? EXIT-FAILED !! 0 }
        if $!g.brief {
            my $state = $failed ?? 'unreachable' !! (%s<syncedAt> // '') ne '' ?? 'synced' !! 'never';
            $!w.say(brief-line('registry', registry-url($!home), $state,
                (%s<syncedAt> // ''), (%s<agents> // ''), (%s<skills> // '')));
            return $failed ?? EXIT-FAILED !! 0;
        }
        self.say-where-it-stands($sub, %s, $failed, $told);
    }

    #| What this person shares, sent to the record: how many outcomes went
    #| and were signed, and what the registry would not count.
    method send-the-reports(--> Str) {
        my %r = try { send-reports($!home) } // %();
        return phrase('registry.command.the-reports-were-not-sent', why => $!.message) if $!;
        return phrase('registry.command.nothing-new-to-send') unless %r<sent>;
        the-reports-were-sent(%r);
    }

    method say-where-it-stands(Str $sub, %s, Bool $failed, Str $told --> Int) {
        my $have = (%s<syncedAt> // '') ne '';
        my $read = $failed ?? phrase('registry.command.the-registry-was-not-read')
                !! $have   ?? phrase('registry.command.the-registry-was-read', how-long-ago => age-text(%s<syncedAt>))
                !!            phrase('registry.command.the-registry-was-never-read');
        my $you-are = registry-token($!home) ne ''
            ?? phrase('registry.command.known-to-it-by-your-token')
            !! phrase('registry.command.anyone-without-a-token');
        my @l = header("registry" ~ ($sub eq 'sync' ?? ' sync' !! ''), $read), '';
        @l.append: row-lines('registry:', registry-url($!home));
        @l.append: row-lines('you are:', $you-are);
        my $says-its-problem = $failed || $sub eq 'status';
        @l.append: row-lines('problem:', %s<error>) if (%s<error> // '') ne '' and $says-its-problem;
        @l.append: self.rows-on-the-copy-here(%s, $failed);
        @l.append: row-lines('your reports:', $told) if $told ne '';
        @l.append: row-lines('packages:', phrase('registry.command.packages-are-never-served-by-the-registry'));
        @l.push: '';
        @l.push: self.next-step($failed, $have, %s);
        learn-say($!env, @l);
        return $failed ?? EXIT-FAILED !! 0;
    }

    #| The copy of the registry kept here: what it holds, and when it was read.
    method rows-on-the-copy-here(%s, Bool $failed --> List) {
        return row-lines('copy here:', phrase('registry.command.no-copy-here-yet')) if (%s<syncedAt> // '') eq '';
        my $skills = (%s<skills>:exists) ?? %s<skills>.Int !! Int;     # no count where it lists none
        my @l;
        @l.append: row-lines('copy here:', what-the-copy-here-holds(
            (%s<agents> // 0).Int, age-text(%s<syncedAt>), :$skills, still-in-use => $failed));
        if (%s<skillsNote> // '') ne '' {
            @l.append: row-lines('skills:',
                phrase('registry.command.skills-not-listed-by-this-registry', note => %s<skillsNote>));
        }
        @l.List;
    }

    #| The one next step: try again where the registry could not be read;
    #| else see who to ask, or the skills it offers; else read it.
    method next-step(Bool $failed, Bool $have, %s --> Str) {
        if $failed {
            return next-text(phrase('registry.command.try-again-when-it-can-be-reached'), '321 registry sync');
        }
        return next-text(phrase('registry.command.see-who-you-can-ask-here'), '321 agents')
            if $have and (%s<skillsNote> // '') ne '';
        return next-text(phrase('registry.command.see-the-skills-it-offers-you'), '321 skills available') if $have;
        next-text(phrase('registry.command.read-what-you-may-see-and-keep-a-copy'), '321 registry sync');
    }
}

#| `321 registry`: where agents and skills are described, the copy kept
#| here, and the token this person holds.
sub cmd-registry(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $sub = @a ?? @a[0] !! 'status';
    RegistryCommand.new(:$env, :$g, home => home-of($env), :@a, :$json).answer($sub);
}

#| `321 record share [on|off]`: whether this machine adds what its person
#| said of their runs to the record, what goes and what stays, and what
#| is waiting to be sent.
my sub record-share(Env $env, Global $g, IO::Path $home, @a, Bool $json --> Int) {
    my $w = $env.stdout;
    my $word = (@a[1] // '').Str;
    return usage-error($env, 'record', phrase('registry.command.it-is-on-or-off-not', :$word))
        unless $word eq '' | 'on' | 'off';
    my $done = try { set-sharing($home, $word eq 'on') if $word ne ''; True };
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    my $on = sharing-on($home);
    my @p = try { reports-pending($home) } // ();
    my $token = registry-token($home) ne '';
    if $json {
        $w.say(encode-json(%(
            sharing  => $on,
            since    => sharing-since($home),
            registry => registry-url($home),
            token    => $token,
            key      => report-key($home),
            pending  => [ |@p ],
        )));
        return 0;
    }
    return say-the-sharing-as-records($w, $on, @p) if $g.brief;
    say-the-sharing-as-a-screen($env, $home, $on, $token, @p);
}

#| Sharing for a tool: whether it is on and how many reports wait, then a
#| line a report.
my sub say-the-sharing-as-records($w, $on, @p --> Int) {
    $w.say(brief-line('share', $on ?? 'on' !! 'off', @p.elems));
    for @p {
        $w.say(brief-line('report', .<agent>, .<version>, .<outcome>, (.<tokens> // ''),
            ((.<signature>:exists) ?? 'signed' !! 'unsigned')));
    }
    return 0;
}

#| Sharing for a person: whether it is on, what goes and what stays, the
#| reports waiting to be sent, and the next step.
my sub say-the-sharing-as-a-screen(Env $env, IO::Path $home, $on, $token, @p --> Int) {
    my @l = header('record share', $on ?? 'on' !! 'off'), '';
    @l.append: row-lines('sharing:', $on
        ?? phrase('registry.command.sharing-is-on-and-sends-to', registry => registry-url($home))
        !! phrase('registry.command.sharing-is-off-nothing-leaves'));
    @l.append: row-lines('goes:', phrase('registry.command.what-goes-in-a-report'));
    @l.append: row-lines('stays:', phrase('registry.command.what-stays-on-this-machine'));
    @l.append: row-lines('to send:', phrase('registry.command.runs-waiting-to-be-sent', n => @p.elems));
    @l.append: row-lines('signed:', how-the-reports-are-signed($home, @p)) if @p;
    @l.append: row-lines('token:', phrase('registry.command.no-token-so-reports-are-not-taken')) if $on and not $token;
    if @p {
        @l.push: '';
        @l.push: line-of-a-report($_) for @p.head(8);
        @l.push: phrase('registry.command.and-so-many-more', more => @p.elems - 8) if @p.elems > 8;
    }
    @l.push: '';
    @l.push: next-step-for-sharing($on, $token, @p);
    learn-say($env, @l);
    return 0;
}

#| Whether the reports waiting carry the signature this 321 gave their
#| receipts, and why not where they do not.
my sub how-the-reports-are-signed(IO::Path $home, @p --> Str) {
    my $sg = @p.grep({ .<signature>:exists }).elems;
    return phrase('registry.command.so-many-carry-the-signature', signed => $sg) if $sg;
    return phrase('registry.command.none-signed-by-the-key-here-now') if report-key($home);
    phrase('registry.command.no-key-here-to-sign-with');
}

#| One report waiting to be sent: the agent, its version, the outcome and
#| the tokens it used.
my sub line-of-a-report($r --> Str) {
    sprintf('  %-22s %-10s %-10s %s', $r<agent>, ($r<version> || '-'), $r<outcome>,
        ($r<tokens>.defined
            ?? phrase('registry.command.so-many-tokens', count => count-text($r<tokens>))
            !! phrase('registry.command.tokens-not-reported')));
}

#| The one next step for sharing: turn it on, say who you are, send what
#| waits, or say what came of a run.
my sub next-step-for-sharing($on, $token, @p --> Str) {
    return next-text(phrase('registry.command.add-what-you-said-to-the-record'), '321 record share on') unless $on;
    return next-text(phrase('registry.command.say-who-you-are-to-the-registry'), '321 registry token') unless $token;
    return next-text(phrase('registry.command.send-the-reports'), '321 registry sync') if @p;
    next-text(phrase('registry.command.say-what-came-of-a-run-to-send-it'), '321 outcome accepted');
}

#| `321 record AGENT`: how that agent's versions have done, as reported.
my sub record-of-an-agent(Env $env, Global $g, IO::Path $home, @a, Bool $json --> Int) {
    my $w = $env.stdout;
    my %r = try { agent-record($home, @a[0]) } // %();
    if $! {
        $env.stderr.say("321: {$!.message}");
        $env.stderr.say(next-text(phrase('registry.command.see-the-agents-the-registry-holds'), '321 registry sync'));
        return EXIT-FAILED;
    }
    if $json { $w.say(encode-json(%r)); return 0 }
    my @v = @(%r<versions> // []).grep(Associative);
    if $g.brief {
        $w.say(brief-line('record', (%r<agent> // ''), (.<version> // ''), (.<enough> ?? 'enough' !! 'few'),
            (.<reports> // ''), (.<accounts> // ''),
            ((.<outcomes> // {})<accepted> // ''), ((.<tokens> // {})<median> // ''))) for @v;
        return 0;
    }
    my $name = (%r<agent> // record-name(@a[0])).Str;
    my @l = header("record $name", phrase('registry.command.so-many-versions-reported', n => @v.elems)), '';
    for @v -> %v {
        my @t = version-lines(%v);
        @l.append: row-lines(@t[0] ~ ':', @t[1 .. *].join('; '));
    }
    my %min = (%r<minimum> // {}).Hash;
    my $shown-at = %min
        ?? phrase('registry.command.when-a-version-shows-its-figures',
            reports => %min<reports> // '?', accounts => %min<accounts> // '?')
        !! '';
    @l.append: row-lines('basis:',
        (%r<basis> // phrase('registry.command.reported-by-people-who-ran-it')).Str ~ $shown-at);
    if @v.first({ .<signed> ~~ Associative }) {
        @l.append: row-lines('signed:', phrase('registry.command.what-a-signed-report-carries'));
    }
    @l.push: '';
    @l.push: sharing-on($home)
        ?? next-text(phrase('registry.command.say-what-came-of-a-run-to-join-the-record'), '321 outcome accepted')
        !! next-text(phrase('registry.command.add-what-you-said-to-the-record'), '321 record share on');
    learn-say($env, @l);
    0;
}

#| `321 record`: how an agent's versions have done, as the people who ran
#| them reported; and whether this machine adds what its person said.
sub cmd-record(Env $env, Global $g, @args --> Int) is export {
    my $home = home-of($env);
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    return usage-error($env, 'record', phrase('registry.command.name-an-agent-or-say-share')) unless @a;
    return record-share($env, $g, $home, @a, $json) if @a[0] eq 'share';
    record-of-an-agent($env, $g, $home, @a, $json);
}
