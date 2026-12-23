# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Terrain;

#| `321 resources`, `operations`, `issuers` and `reports`: the doors to the Terrain commands.

use Do321::JSON;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::CLI::Command::Operations;
use Do321::CLI::Command::Issuers;
use Do321::CLI::Command::Reports;
use Do321::Run::Resources;
use Do321::CLI::Env;
use Do321::CLI::Learnt;
use Do321::Words;

#| `321 resources`, asked once, with a method for each thing it can be asked.
my class ResourcesCommand {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has @.a;                 # the words after the verb
    has Bool $.json;
    has $!w;

    submethod TWEAK { $!w = $!env.stdout }

    method answer(Str $sub --> Int) {
        given $sub {
            when 'list'   { self.list-them }
            when 'add'    { self.add-one }
            when 'remove' { self.remove-one }
            default { return usage-error($!env, 'resources', phrase('terrain.resources-has-no-such-word', :$sub)) }
        }
    }

    method list-them(--> Int) {
        my @r = resources($!home);
        if $!json { $!w.say(encode-json(%( schema => SCHEMA-RESOURCES, resources => [ |@r ] ))); return 0 }
        if $!g.brief { $!w.say(brief-line(.<name>, .<kind>, .<path>, .<url> // '')) for @r; return 0 }
        unless @r {
            learn-say($!env, [header('resources', phrase('terrain.no-resources-yet')), '',
                phrase('terrain.what-a-resource-is'), '',
                next-text(phrase('terrain.say-where-one-is-on-this-machine'), '321 resources add NAME PATH')]);
            return 0;
        }
        my @lines = header('resources', phrase('terrain.resources-on-this-machine', n => +@r)), '';
        for @r -> %r {
            @lines.append(row-lines(%r<name> ~ ':',
                phrase('terrain.a-resource-at-its-path', kind => kind-in-words(%r<kind>), path => %r<path>)));
            @lines.append(row-lines('', phrase('terrain.known-as-its-address', url => %r<url>)))
                if (%r<url> // '') ne '';
        }
        my $name = @r[0]<name>;
        @lines.push('',
            next-text(phrase('terrain.give-one-to-a-run-to-read-or-change'),
                phrase('terrain.with-it-and-how-to-change-it', :$name)));
        learn-say($!env, @lines);
        return 0;
    }

    method add-one(--> Int) {
        my $url = '';
        my @p;
        while @!a {
            my $f = @!a.shift;
            if $f eq '--url' { $url = self.the-address-given // return EXIT-USAGE; next }
            return usage-error($!env, 'resources', phrase('terrain.add-takes-only-url', flag => $f))
                if $f.starts-with('--');
            @p.push($f);
        }
        unless @p == 2 {
            return usage-error($!env, 'resources', phrase('terrain.say-its-name-and-where-it-is'));
        }
        # a checkout says what it is known by; asked only when not told
        if $url eq '' and kind-at(@p[1]) eq 'git' {
            my $o = self.origin-of-the-checkout(@p[1]);
            $url = $o if $o ~~ Str and $o ne '' and address-problem($o) eq '';
        }
        my ($r, $why) = add-resource($!home, @p[0], @p[1], :$url);
        with $why { $!env.stderr.say("321: $why"); return 3 }
        if $!json { $!w.say(encode-json($r)); return 0 }
        if $!g.brief { $!w.say(brief-line($r<name>, $r<kind>, $r<path>, $r<url> // '')); return 0 }
        learn-say($!env, [header('resources add', $r<name>), '',
            |row-lines('resource:',
                phrase('terrain.a-resource-at-its-path', kind => kind-in-words($r<kind>), path => $r<path>)),
            |(($r<url> // '') ne '' ?? row-lines('known as:', $r<url>) !! ()),
            |row-lines('kept in:', phrase('terrain.kept-on-this-machine')), '',
            next-text(phrase('terrain.give-it-to-a-run'), "321 --with {$r<name>} <agent> <request...>")]);
        return 0;
    }

    #| The address after --url, taken from the words left; Nil, said,
    #| where there is none.
    method the-address-given {
        my $url = (@!a.shift // '').Str;
        return $url if $url ne '';
        usage-error($!env, 'resources', phrase('terrain.url-needs-the-address'));
        Nil;
    }

    #| What a checkout says it is known by: its origin's address, '' where
    #| git says it has none, and nothing where git could not be asked.
    method origin-of-the-checkout($path) {
        try {
            my $p = run 'git', '-C', $path, 'remote', 'get-url', 'origin', :out, :err;
            my $t = $p.out.slurp(:close).trim;
            $p.err.slurp(:close);
            $p.exitcode == 0 ?? $t !! '';
        }
    }

    method remove-one(--> Int) {
        return usage-error($!env, 'resources', phrase('terrain.say-which-to-remove')) unless @!a == 1;
        unless remove-resource($!home, @!a[0]) {
            $!env.stderr.say(phrase('terrain.no-resource-is-called', name => @!a[0]));
            return 3;
        }
        if $!json { $!w.say(encode-json(%( removed => @!a[0] ))); return 0 }
        if $!g.brief { $!w.say(brief-line(@!a[0], 'removed')); return 0 }
        learn-say($!env, [header('resources remove', @!a[0]), '',
            phrase('terrain.no-longer-knows-where', name => @!a[0]), '',
            next-text(phrase('terrain.see-what-is-left'), '321 resources')]);
        return 0;
    }
}

#| A resource's kind in a person's words.
my sub kind-in-words($kind) {
    my %words =
        git  => 'repository',
        dir  => 'directory',
        file => 'file';
    %words{$kind} // $kind;
}

#| `321 resources`: what a run can be given besides its workspace, and
#| where each is on this machine.
sub cmd-resources(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $sub = @a ?? @a.shift !! 'list';
    ResourcesCommand.new(:$env, :$g, home => home-of($env), :@a, :$json).answer($sub);
}

#| `321 operations` and `321 reports`: agent work in this repository, step by
#| step, and what each action left.  The screens are Do321::CLI::Command::Operations.
my sub operation-flags(Global $g, @args --> List) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    my $brief = $g.brief || so @a.first('--brief');
    (@a.grep({ $_ ne '--json' && $_ ne '--brief' }).Array, $json, $brief);
}

sub cmd-operations(Env $env, Global $g, @args --> Int) is export {
    my ($a, $json, $brief) = operation-flags($g, @args);
    operations-command($env, place-here($g), @$a, :$json, :$brief, home => home-of($env));
}

sub cmd-issuers(Env $env, Global $g, @args --> Int) is export {
    my ($a, $json, $brief) = operation-flags($g, @args);
    issuers-command($env, @$a, :$json, :$brief, home => home-of($env));
}

sub cmd-reports(Env $env, Global $g, @args --> Int) is export {
    my ($a, $json, $brief) = operation-flags($g, @args);
    reports-command($env, place-here($g), home-of($env), @$a, :$json, :$brief);
}
