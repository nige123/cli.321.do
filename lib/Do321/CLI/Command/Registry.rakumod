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

sub age-text(Str $iso --> Str) is export {
    my $t = try DateTime.new($iso);
    return 'never' without $t;
    my $s = (now - $t.Instant).Int max 0;
    return 'just now' if $s < 120;
    return "{$s div 60} minutes ago" if $s < 7200;
    return "{$s div 3600} hours ago" if $s < 172800;
    "{$s div 86400} days ago";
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
            default { return usage-error($!env, 'registry', "it is sync, token or use, not '$sub'") }
        }
    }

    method use-another(--> Int) {
        if @!a < 2 || !(@!a[1] ~~ / ^ [ 'https://' | 'http://' | 'file://' ] /) {
            return usage-error($!env, 'registry', 'say which registry: 321 registry use URL');
        }
        set-registry-url($!home, @!a[1]);
        if $!json { $!w.say(encode-json(%( url => registry-url($!home) ))); return 0 }
        if $!g.brief { $!w.say(brief-line('registry', registry-url($!home))); return 0 }
        learn-say($!env, [header('registry use', registry-url($!home)), '',
            |row-lines('registry:', registry-url($!home)),
            |row-lines('copy:', 'the copy kept here is of the registry it was read from; sync reads this one'), '',
            next-text('read it', '321 registry sync')]);
        return 0;
    }

    method take-a-token(--> Int) {
        my $t = ($!env.stdin.next // '').trim;
        set-registry-token($!home, $t);
        if $!json { $!w.say(encode-json(%( token => ($t ne '' ?? 'set' !! 'removed') ))); return 0 }
        if $!g.brief { $!w.say(brief-line('token', $t ne '' ?? 'set' !! 'removed')); return 0 }
        my $kept = $t ne ''
            ?? 'kept in ~/.321/registry-token, readable by you alone; it is never shown'
            !! 'none: the registry is read as anyone may read it';
        learn-say($!env, [header('registry token', $t ne '' ?? 'set' !! 'removed'), '',
            |row-lines('token:', $kept), '',
            next-text('read what it lets you see', '321 registry sync')]);
        return 0;
    }

    #| sync reads the registry, and sends what this person shares; status
    #| says what the copy here was when it was last read.
    method read-or-say-where-it-stands(Str $sub --> Int) {
        my %s = try { $sub eq 'sync' ?? registry-sync($!home) !! registry-state($!home) } // %();
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
        my $failed = $sub eq 'sync' && (%s<error> // '') ne '';
        my $told = '';
        if $sub eq 'sync' && !$failed && sharing-on($!home) {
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
        return "not sent: {$!.message}" if $!;
        return 'nothing new to send' unless %r<sent>;
        "{many-of(%r<sent>, 'outcome')} sent to the record"
            ~ (%r<signed> ?? ", {%r<signed>} signed" !! '')
            ~ (%r<duplicateReceipt> ?? "; {%r<duplicateReceipt>} already counted from another account" !! '')
            ~ (%r<unknownAgent> ?? "; {%r<unknownAgent>} for agents the registry does not hold" !! '');
    }

    method say-where-it-stands(Str $sub, %s, Bool $failed, Str $told --> Int) {
        my $have = (%s<syncedAt> // '') ne '';
        my $read = $failed ?? 'not read' !! $have ?? "read {age-text(%s<syncedAt>)}" !! 'never read';
        my $you-are = registry-token($!home) ne ''
            ?? 'known to it by your token'
            !! 'anyone: no token, so public descriptions only';
        my @l = header("registry" ~ ($sub eq 'sync' ?? ' sync' !! ''), $read), '';
        @l.append: row-lines('registry:', registry-url($!home));
        @l.append: row-lines('you are:', $you-are);
        @l.append: row-lines('problem:', %s<error>) if (%s<error> // '') ne '' && ($failed || $sub eq 'status');
        @l.append: self.rows-on-the-copy-here(%s, $failed);
        @l.append: row-lines('your reports:', $told) if $told ne '';
        @l.append: row-lines('packages:',
            'never served by the registry: an agent runs from a package pinned in your trust file');
        @l.push: '';
        @l.push: self.next-step($failed, $have, %s);
        learn-say($!env, @l);
        return $failed ?? EXIT-FAILED !! 0;
    }

    #| The copy of the registry kept here: what it holds, and when it was read.
    method rows-on-the-copy-here(%s, Bool $failed --> List) {
        return row-lines('copy here:', 'none yet') unless (%s<syncedAt> // '') ne '';
        my $skills = (%s<skills>:exists) ?? ", {many-of(%s<skills>.Int, 'skill')}" !! '';
        my $in-use = $failed ?? '; still in use' !! '';
        my @l;
        @l.append: row-lines('copy here:',
            "{many-of((%s<agents> // 0).Int, 'agent')}" ~ $skills ~ ", read {age-text(%s<syncedAt>)}" ~ $in-use);
        @l.append: row-lines('skills:', "not listed by this registry ({%s<skillsNote>})")
            if (%s<skillsNote> // '') ne '';
        @l.List;
    }

    #| The one next step: try again where the registry could not be read;
    #| else see who to ask, or the skills it offers; else read it.
    method next-step(Bool $failed, Bool $have, %s --> Str) {
        if $failed {
            return next-text('321 goes on working from what is here; try again when it can be reached',
                '321 registry sync');
        }
        return next-text('see who you can ask on this machine', '321 agents') if $have && (%s<skillsNote> // '') ne '';
        return next-text('see the skills it offers you', '321 skills available') if $have;
        next-text('read what you may see, and keep a copy', '321 registry sync');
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
    return usage-error($env, 'record', "it is on or off, not '$word'") unless $word eq '' | 'on' | 'off';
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
        ?? "on: 321 registry sync sends what you said of your runs to {registry-url($home)}"
        !! 'off: nothing about your runs leaves this machine');
    @l.append: row-lines('goes:', 'for a run you gave an outcome: the agent and its version, the harness, '
        ~ 'how it ended, your outcome, tokens, cost, time, attempts');
    @l.append: row-lines('stays:', 'the request, files, paths, lessons, your notes and the run id');
    @l.append: row-lines('to send:', @p ?? many-of(@p.elems, 'run') !! 'nothing: no run with an outcome is waiting');
    @l.append: row-lines('signed:', how-the-reports-are-signed($home, @p)) if @p;
    @l.append: row-lines('token:', 'none: the registry takes reports only from someone it knows') if $on && !$token;
    if @p {
        @l.push: '';
        @l.push: line-of-a-report($_) for @p.head(8);
        @l.push: "  and {@p.elems - 8} more" if @p.elems > 8;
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
    return "$sg of them carry the signature this 321 gave their receipt; its public key goes too" if $sg;
    return 'none of them: their receipts were not signed by the key here now' if report-key($home);
    'none: this 321 has no key (321 key new makes one, for receipts from then on)';
}

#| One report waiting to be sent: the agent, its version, the outcome and
#| the tokens it used.
my sub line-of-a-report($r --> Str) {
    sprintf('  %-22s %-10s %-10s %s', $r<agent>, ($r<version> || '-'), $r<outcome>,
        ($r<tokens>.defined ?? count-text($r<tokens>) ~ ' tokens' !! 'tokens not reported'));
}

#| The one next step for sharing: turn it on, say who you are, send what
#| waits, or say what came of a run.
my sub next-step-for-sharing($on, $token, @p --> Str) {
    return next-text('add what you said of your runs to the record', '321 record share on') unless $on;
    return next-text('say who you are to the registry', '321 registry token') unless $token;
    return next-text('send them', '321 registry sync') if @p;
    next-text('say what came of a run, and it can be sent', '321 outcome accepted');
}

#| `321 record AGENT`: how that agent's versions have done, as reported.
my sub record-of-an-agent(Env $env, Global $g, IO::Path $home, @a, Bool $json --> Int) {
    my $w = $env.stdout;
    my %r = try { agent-record($home, @a[0]) } // %();
    if $! {
        $env.stderr.say("321: {$!.message}");
        $env.stderr.say(next-text('see the agents the registry holds', '321 registry sync'));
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
    my @l = header("record $name", @v ?? many-of(@v.elems, 'version') ~ ' reported' !! 'no reports yet'), '';
    for @v -> %v {
        my @t = version-lines(%v);
        @l.append: row-lines(@t[0] ~ ':', @t[1 .. *].join('; '));
    }
    my %min = (%r<minimum> // {}).Hash;
    my $shown-at = %min
        ?? "; a version shows its figures at {%min<reports> // '?'} reports from {%min<accounts> // '?'} accounts"
        !! '';
    @l.append: row-lines('basis:', (%r<basis> // 'reported by people who ran it').Str ~ $shown-at);
    if @v.first({ .<signed> ~~ Associative }) {
        @l.append: row-lines('signed:', 'a signed report carries the signature of a key its reporter registered: '
            ~ 'a receipt was written, which does not make its figures true');
    }
    @l.push: '';
    @l.push: sharing-on($home)
        ?? next-text('say what came of a run of yours, and it joins the record', '321 outcome accepted')
        !! next-text('add what you said of your runs to the record', '321 record share on');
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
    return usage-error($env, 'record', 'name an agent, or say share: 321 record 1da') unless @a;
    return record-share($env, $g, $home, @a, $json) if @a[0] eq 'share';
    record-of-an-agent($env, $g, $home, @a, $json);
}
