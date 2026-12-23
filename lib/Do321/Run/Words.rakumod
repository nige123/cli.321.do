# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Words;

#| The words that act on runs, said the same way in two places: at the
#| shell, one at a time ('321 stop 3by'), and on Mission Control's input
#| line ('/stop'), where a run left out is the one you are on.  One list
#| and one parser, so the two cannot drift: a word learnt in one place
#| works in the other.
#|
#| It carries no behaviour.  Parsing says what was asked; the shell and
#| the screen each carry it out and say what came of it in their own way.

class RunWord is export {
    has Str  $.name is required;
    #| How it is said, after the word.
    has Str  $.usage is required;
    has Str  $.what is required;
    #| Only on the screen: there is nothing to find or view at a shell.
    has Bool $.screen-only = False;
}

constant RUN-VIEWS is export = <all active needs flow lines table evidence>;

#| Every word, in the order the screen offers them.
sub run-words(--> List) is export {
    (
    RunWord.new(name => 'start',
        usage => '[--harness NAME] [--isolate] [--lease NAME] [--with NAME[:write]] [--grant CAP] <agent> <request...>',
        what  => 'start a run that keeps going when you leave'),
    RunWord.new(name => 'steer',   usage => '<run> <words...>', what => 'say something to a run while it works'),
    RunWord.new(name => 'hold',    usage => '<run>',            what => 'end its current step now and wait'),
    RunWord.new(name => 'resume',  usage => '<run>',            what => 'carry on a held run where it was'),
    RunWord.new(name => 'stop',    usage => '<run> [--force]',  what => 'ask a run to stop, and wait for its own word'),
    RunWord.new(name => 'restart', usage => '<run> [--harness NAME] [--grant CAP] [--skill ID]',
        what  => "run an ended run's request again, with its own budget"),
    RunWord.new(name => 'attach',  usage => '<run>',            what => 'open Mission Control on one run'),
    RunWord.new(name => 'find',    usage => '<words...>',       what => "find words in this run's conversation",
        :screen-only),
    RunWord.new(name => 'edit',    usage => '[words...]',
        what  => 'write what you are saying in your own editor ($EDITOR)', :screen-only),
    RunWord.new(name => 'view',    usage => '[all|active|needs|flow|lines|table|evidence]',
        what  => 'which runs the deck shows, as the flow, a line per agent or a table; '
                 ~ 'evidence shows or hides a run\'s',
        :screen-only),
    RunWord.new(name => 'pft',     usage => '<words...>',
        what  => 'please fix this: a note for whoever mends 321, with this screen; kept on this machine', :screen-only),
    RunWord.new(name => 'help',    usage => '',
        what  => 'every word and key of this screen', :screen-only),
    RunWord.new(name => 'quit',    usage => '',
        what  => 'leave Mission Control; every run keeps going', :screen-only),
    )
}

sub run-word(Str $name --> RunWord) is export { run-words().first({ .name eq $name }) }

#| The words a screen line could be finishing: '/st' offers start, steer
#| and stop.
sub run-words-starting(Str $prefix, Bool :$screen = True --> List) is export {
    run-words().grep({ ($screen || !.screen-only) && .name.starts-with($prefix) }).List;
}

#| What each option of start that takes a word wants after it.
my constant WHAT-AN-OPTION-OF-START-NEEDS = %(
    '--harness'   => 'a name; 321 harness can lists them',
    '--grant'     => 'a capability the agent lists as optional',
    '--with'      => 'a resource name; 321 resources lists them',
    '--step'      => 'a step: OPERATION/STEP',
    '--recall'    => 'a report\'s address',
    '--schema'    => 'the name of an output schema the agent\'s package lists',
    '--workspace' => 'a directory',
    '--package'   => 'a work package file',
    '--continue'  => 'a receipt file',
    '--follows'   => 'a receipt file',
    '--signature' => 'the file of the package\'s signature',
);

#| The words after a run word, as they are read: those still to come, and what has been made of them so far.
my class WordsBeingRead {
    has $.verb is required;
    has Bool $.screen = False;
    has @.a;        # the words still to come
    has %!r;        # what was asked, so far

    submethod TWEAK {
        %!r =
            verb      => $!verb,
            run       => '',
            words     => '',
            harness   => '',
            isolate   => False,
            workspace => '',
            with      => [],
            grant     => [],
            skill     => [],
            step      => '',
            recall    => [],
            lease     => [],
            schema    => '',
            force     => False,
            yes       => False,
            view      => '',
            package   => '',
            continue  => '',
            follows   => '',
            signature => '',
            json      => False,
            brief     => False;
    }

    method !err(Str $e --> Hash) { %( |%!r, error => $e ) }

    method read(--> Hash) {
        my $w = run-word($!verb);
        return self!err("'$!verb' is not a run word") without $w;
        return self!err("'$!verb' is for Mission Control's screen") if $w.screen-only and not $!screen;
        # the request or the steer is the person's own, word for word: options
        # come before it, never inside it
        given $!verb {
            when 'start'        { return self!read-a-start }
            when 'steer'        { return self!read-a-steer }
            when 'find'         { return self!read-what-to-find }
            when 'edit' | 'pft' { %!r<words> = @!a.join(' '); return %!r }
            when 'view'         { return self!read-a-view }
            when 'quit'         { return self!read-a-quit }
            when 'help'         { return %!r }
        }
        self!read-one-run-and-its-options;
    }

    method !read-a-start(--> Hash) {
        while @!a and @!a[0].starts-with('--') {
            with self!take-an-option-of-start(@!a.shift) { return $_ }
        }
        return self!read-a-package-start if %!r<package> ne '';
        return self!err('--continue goes with --package') if %!r<continue> ne '';
        return self!err('--follows goes with --package') if %!r<follows> ne '';
        return self!err('say which agent and what it should do') if @!a < 2;
        %!r<run> = '';
        # '@b1ll' is the agent b1ll: a mention is a label, and names it as
        # well as its bare name does.  An id is never a mention: '@' before
        # one is left as typed, and refused with the rest of it.
        %!r<agent> = @!a.shift;
        %!r<agent> .= substr(1) if %!r<agent> ~~ /^ '@' <-[/]>+ $/;
        %!r<words> = @!a.join(' ');
        return %!r;
    }

    #| One option of start.  Gives what is wrong with it, or nothing where the next word follows.
    method !take-an-option-of-start($option --> Hash) {
        given $option {
            when '--isolate' { %!r<isolate> = True }
            when '--lease'   { return self!take-a-lease }
            # the forms a pipe asks for are accepted anywhere around
            # the word; after the agent they are the request's own
            when '--json'    { %!r<json> = True }
            when '--brief'   { %!r<brief> = True }
            when '--plain'   { }
            default          { return self!take-the-word-after($_) }
        }
        Hash;
    }

    #| An option of start that takes the word after it: the word is kept
    #| under the option's name, or what is wrong is said.
    method !take-the-word-after($option --> Hash) {
        my $needs = WHAT-AN-OPTION-OF-START-NEEDS{$option};
        return self!err("'$option' is not an option of start") without $needs;
        return self!err("$option needs $needs") unless @!a;
        my $name = $option.substr(2);
        # these may be said more than once, and each is kept
        if $name eq 'grant' | 'with' | 'recall' {
            %!r{$name}.push(@!a.shift);
            return Hash;
        }
        %!r{$name} = @!a.shift;
        Hash;
    }

    method !take-a-lease(--> Hash) {
        return self!err('--lease needs the name of what it holds, as port:3000 or db:dev') unless @!a;
        my $l = @!a.shift;
        return self!err("--lease $l: a name is letters, digits and . _ : / @ -, up to 100")
            unless $l ~~ /^ <[a..z A..Z 0..9]> <[a..z A..Z 0..9 . _ : / @ -]> ** 0..99 $/;
        %!r<lease>.push($l);
        Hash;
    }

    #| A package arrives whole: it says which agent and what.
    method !read-a-package-start(--> Hash) {
        return self!err('--package takes the package file alone, not an agent and a request') if @!a;
        return self!err('--isolate is for a run 321 builds; a package names its own workspace') if %!r<isolate>;
        return self!err('--continue goes on with the same package, --follows comes after another: give one')
            if %!r<continue> ne '' and %!r<follows> ne '';
        %!r;
    }

    method !read-a-steer(--> Hash) {
        # on the screen the run is the one you are on
        unless $!screen {
            return self!err('say which run, then what to tell it') if @!a < 2;
            %!r<run> = @!a.shift;
        }
        return self!err('say what to tell it') unless @!a;
        %!r<words> = @!a.join(' ');
        return %!r;
    }

    method !read-what-to-find(--> Hash) {
        return self!err('say what to find') unless @!a;
        %!r<words> = @!a.join(' ');
        return %!r;
    }

    method !read-a-view(--> Hash) {
        my $is-no-view = so @!a && @!a[0] ne any(RUN-VIEWS);
        return self!err('view takes one of: ' ~ RUN-VIEWS.join(', ')) if @!a > 1 or $is-no-view;
        %!r<view> = @!a ?? @!a[0] !! '';
        return %!r;
    }

    method !read-a-quit(--> Hash) {
        return self!err('quit takes nothing after it') if @!a;
        return %!r;
    }

    #| Stop, hold, resume, restart, attach: one run, and their own options.
    method !read-one-run-and-its-options(--> Hash) {
        my @runs;
        while @!a {
            my $x = @!a.shift;
            unless $x.starts-with('--') { @runs.push($x); next }
            with self!take-an-option-of-a-run($x) { return $_ }
        }
        return self!err("say one run; its last three characters will do") if @runs > 1;
        my $must-say-which = !$!screen || $!verb eq 'attach';
        return self!err("say which run; its last three characters will do") if not @runs and $must-say-which;
        %!r<run> = @runs ?? @runs[0] !! '';
        %!r;
    }

    #| One option of a word that acts on a run.  Gives what is wrong with it, or nothing where the next word follows.
    method !take-an-option-of-a-run($x --> Hash) {
        given $x {
            when '--force'   {
                return self!err("'--force' is not an option of $!verb") unless $!verb eq 'stop';
                %!r<force> = True;
            }
            when '--yes'     {
                return self!err("'--yes' is not an option of $!verb") unless $!verb eq 'restart';
                %!r<yes> = True;
            }
            when '--harness' {
                return self!err("'--harness' is not an option of $!verb") unless $!verb eq 'restart';
                return self!err('--harness needs a name; 321 harness can lists them') unless @!a;
                %!r<harness> = @!a.shift;
            }
            when '--grant' | '--skill' {
                return self!err("'$x' is not an option of $!verb") unless $!verb eq 'restart';
                return self!err("$x needs a name") unless @!a;
                %!r{$x.substr(2)}.push(@!a.shift);
            }
            default { return self!err("'$x' is not an option of $!verb") }
        }
        Hash;
    }
}

#| What was asked, from the words after the command word.  On the screen
#| a run may be left out; at the shell it never may.  Returns a hash: verb,
#| run (a name, or '' for the one you are on), words (the request, the
#| steer or what to find, word for word), harness, isolate, workspace,
#| force, yes, view; or error, saying what is wrong in one line.
#| Also under the :parse tag, for a module that wants the parser alone.
sub parse-run-words(Str $verb, @args, Bool :$screen = False --> Hash) is export(:DEFAULT, :parse) {
    WordsBeingRead.new(:$verb, :$screen, a => [ |@args ]).read;
}

#| A line typed on the screen: '/stop 3by' is the word stop, '//x' is the
#| text '/x' sent as a steer, and anything else is a steer.  Returns the
#| same hash as parse-run-words, with verb 'steer' for plain text.
sub parse-run-line(Str $line --> Hash) is export {
    my $t = $line.trim;
    return parse-run-words('steer', [$t.substr(1)], :screen) if $t.starts-with('//');
    return parse-run-words('steer', [$t], :screen) unless $t.starts-with('/');
    my @w = $t.substr(1).words;
    # a slash alone asks what the words are
    return parse-run-words('help', [], :screen) unless @w;
    my $verb = @w.shift;
    with run-word($verb) { return parse-run-words($verb, @w, :screen) }
    my @near = run-words-starting($verb);
    return parse-run-words(@near[0].name, @w, :screen) if @near == 1;
    %( verb => $verb, error => @near
        ?? "/$verb could be {@near.map({ '/' ~ .name }).join(' or ')}"
        !! "/$verb is not a word here; /help lists them" );
}
