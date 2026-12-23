# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ClaudeCode::Stream;

#| Reading Claude Code's stream as it runs: each line becomes an event,
#| and the closing envelope the summary of the attempt.

use Do321::JSON;
use Do321::Protocol;
use Do321::Run::Tool;
use Do321::Harness::Reading;
use Do321::Harness::Adapter :DEFAULT, :parts;

#| The tools the harness says it would not let the agent use, by name where it gives one.
sub denials-it-names($env --> Array) {
    my @denials;
    for @($env<permission_denials> // []) -> $d {
        if $d ~~ Str { @denials.push($d) }
        elsif $d ~~ Associative and $d<tool_name> ~~ Str and $d<tool_name> ne '' { @denials.push($d<tool_name>) }
        else { @denials.push(encode-json($d)) }
    }
    @denials;
}

#| Each kind of token, by 321's name for it and Claude Code's.
my constant TOKEN-KINDS = (
    input      => 'input_tokens',
    output     => 'output_tokens',
    cacheRead  => 'cache_read_input_tokens',
    cacheWrite => 'cache_creation_input_tokens',
);

#| The harness's own count of tokens, when its result carries one: what
#| went in, what came out, and what was read from or written to its cache.
sub tokens-it-counted($env --> Hash) {
    my %usage;
    return %usage unless $env<usage> ~~ Associative;
    for TOKEN-KINDS -> $p {
        my $v = $env<usage>{$p.value};
        %usage{$p.key} = $v.Int if $v ~~ Numeric;
    }
    %usage;
}

#| What the agent answered in the shape it was asked for, added to what
#| the result says: its own summary, whether it stopped to ask or found
#| nothing to change, each condition, a plan of work, and what it needs.
sub note-its-answer(%args, $o) {
    %args<summary> = $o<summary> if $o<summary> ~~ Str and $o<summary> ne '';
    %args<blocked> = str-of($o<status>) eq 'blocked';
    %args<blocked-on> = str-of($o<blocked_on>);
    %args<no-change> = str-of($o<status>) eq 'no_change';
    my @conditions = @($o<conditions> // []).grep(Associative);
    %args<conditions> = [ @conditions.map({ %( met => so $_<met>, proof => str-of($_<proof>) ) }) ];
    # a plan of work, from an agent that delegates: kept as it was given,
    # in the shape the receipt has room for, and nothing more
    %args<units> = [ @($o<units> // []).grep(Associative).map({ unit-as-given($_) }) ];
    %args<needs> = needs-of($o);
}

#| One unit of a delegating agent's plan, as it gave it.
sub unit-as-given($u --> Hash) {
    %(
        id      => str-of($u<id>),
        agent   => str-of($u<agent>),
        request => str-of($u<request>),
        |(($u<after> // []) ~~ Positional ?? (after => [ @($u<after>).grep(Str) ]) !! ()),
        |(str-of($u<reviews>) ne '' ?? (reviews => str-of($u<reviews>)) !! ()),
    );
}

#| A result object read out of one line; Summary:U for anything that is
#| not one.
sub parse-envelope(Str $line --> Summary) is export {
    my $env = try parse-json($line);
    return Summary if $! or $env !~~ Associative or $env<type> ne 'result';
    my @denials = denials-it-names($env);
    my %args =
        summary         => str-of($env<result>),
        stop-reason     => str-of($env<stop_reason>),
        terminal-reason => str-of($env<terminal_reason>),
        subtype         => str-of($env<subtype>),
        is-error        => so $env<is_error>,
        session-ref     => str-of($env<session_id>),
        cost-usd        => ($env<total_cost_usd> ~~ Numeric ?? $env<total_cost_usd> !! 0),
        turns           => ($env<num_turns> ~~ Numeric ?? $env<num_turns>.Int !! 0),
        denials         => @denials,
        errors          => [ |@($env<errors> // []).grep(Str) ];
    my %usage = tokens-it-counted($env);
    note-its-answer(%args, $env<structured_output>) if $env<structured_output> ~~ Associative;
    # The list attributes are passed from @ variables, not through %args: a
    # hash value is an item, and an item bound to an @ attribute is one
    # element (Rakudo and Raku++ 5.1 agree; 4.0.1 flattened it).
    my @d = @(%args<denials>:delete);
    my @e = @(%args<errors>:delete);
    my @c = @(%args<conditions>:delete // []);
    my @u = @(%args<units>:delete // []);
    my %n = (%args<needs>:delete) // %();
    Summary.new(|%args, :denials(@d), :errors(@e), :conditions(@c), :units(@u), :needs(%n), :%usage);
}

sub tool-target($input --> Str) {
    return '' unless $input ~~ Associative;
    return $input<file_path>.IO.basename if $input<file_path> ~~ Str and $input<file_path> ne '';
    return first-line($input<command>, 60) if $input<command> ~~ Str and $input<command> ne '';
    return first-line($input<pattern>, 40) if $input<pattern> ~~ Str and $input<pattern> ne '';
    '';
}

#| Read the harness's event stream, one line at a time: writes a readable
#| transcript, emits tool events, and returns (envelope or Summary:U,
#| session id from the init event).
class StreamConsumer is export {
    has $.transcript;          # an IO::Handle or Any
    has Control $.ctl;
    has Summary $.envelope;
    has Str $.session = '';
    has Str $.model = '';      # the model the init event names, as Claude Code names it
    has @.said;                # the assistant's own text, in order
    has %!tool-names;          # tool_use id => tool name, to name a result

    method line(Str $line) {
        return if $line.trim eq '';
        with parse-envelope($line) { $!envelope = $_; return }
        my $ev = try parse-json($line);
        return if $! or $ev !~~ Associative;
        given str-of($ev<type>) {
            when 'system'           { self!note-where-it-starts($ev) }
            when 'rate_limit_event' { self!say-it-is-rate-limited }
            when 'user'             { self!note-the-tools-that-failed($ev) }
            when 'assistant'        { self!hear-what-it-says($ev) }
        }
    }

    #| Where the session starts: its id, to take it up again, and the model as the harness names it.
    method !note-where-it-starts($ev) {
        return unless str-of($ev<subtype>) eq 'init';
        $!session = $ev<session_id> if str-of($ev<session_id>) ne '';
        $!model = str-of($ev<model>);
    }

    method !say-it-is-rate-limited {
        self!say("  · rate limited, waiting");
        # the runtime's own note about the run, not the agent's words
        $!ctl.emit.(EVENT-PROGRESS, %( notice => 'rate limited, waiting' )) with $!ctl;
    }

    #| Tool results come back as the user's turn.  Only a failure
    #| is recorded: it is something 321 saw, not the agent's
    #| word.  A success is left out to keep the log small.
    method !note-the-tools-that-failed($ev) {
        my $msg = $ev<message>;
        for @(($msg ~~ Associative ?? $msg<content> !! []) // []) -> $c {
            next unless $c ~~ Associative;
            next unless str-of($c<type>) eq 'tool_result';
            next unless $c<is_error>;
            self!note-a-tool-that-failed($c);
        }
    }

    #| One failure: which tool, and the first of what it said, kept short.
    method !note-a-tool-that-failed($c) {
        my $tool = %!tool-names{str-of($c<tool_use_id>)} // '';
        my $parts = $c<content> ~~ Positional ?? $c<content> !! [];
        my $text = $c<content> ~~ Str ?? $c<content>
            !! @($parts // []).grep(Associative).map({ str-of(.<text>) }).join("\n");
        $text = $text.trim.subst(/\s+/, ' ', :g);
        $text = $text.substr(0, 200) ~ '…' if $text.chars > 200;
        self!say('  · ' ~ ($tool || 'a tool') ~ ' failed' ~ ($text ne '' ?? ": {first-line($text, 100)}" !! ''));
        $!ctl.emit.(EVENT-TOOL-RESULT, %(
            tool  => $tool,
            ok    => False,
            error => $text,
        )) with $!ctl;
    }

    #| What the assistant says, a part at a time: a tool it calls, or its own words.
    method !hear-what-it-says($ev) {
        my $msg = $ev<message>;
        for @(($msg ~~ Associative ?? $msg<content> !! []) // []) -> $c {
            next unless $c ~~ Associative;
            self!hear-a-part($c);
        }
    }

    method !hear-a-part($c) {
        given str-of($c<type>) {
            when 'tool_use' { self!note-a-tool-call($c) }
            when 'text'     { self!note-its-words($c) }
        }
    }

    #| A tool it calls: named for the result that follows, and reported, unless it is only the shape of its answer.
    method !note-a-tool-call($c) {
        %!tool-names{str-of($c<id>)} = str-of($c<name>) if str-of($c<id>) ne '';
        return if str-of($c<name>) eq 'StructuredOutput';
        my $target = tool-target($c<input>);
        self!say('  · ' ~ (str-of($c<name>) ~ ' ' ~ $target).trim);
        $!ctl.emit.(EVENT-TOOL-CALL, %( tool => str-of($c<name>), target => $target )) with $!ctl;
        $!ctl.saw-tool.(str-of($c<name>), $c<input>) with $!ctl;
    }

    #| Its own words: kept in order, written to the transcript, and said as progress.
    method !note-its-words($c) {
        my $t = str-of($c<text>).trim;
        return if $t eq '';
        @!said.push($t);
        self!say($t);
        $!ctl.emit.(EVENT-PROGRESS, %( text => redact(cap-tail($t, 500)) )) with $!ctl;
    }

    method !say(Str $s) { with $!transcript { .say($s) } }
}

sub consume-stream(@lines, $transcript, Control $ctl --> List) is export {
    my $c = StreamConsumer.new(:$transcript, :$ctl);
    $c.line($_) for @lines;
    ($c.envelope, $c.session);
}
