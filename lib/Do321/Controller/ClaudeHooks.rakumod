# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Controller::ClaudeHooks;

#| What 321 knows about Claude Code's hooks, in one place: which native
#| event carries each control, how a controller is wired into a project's
#| settings and taken out again, how a native event becomes a generic
#| action, and how a verdict becomes the answer Claude Code understands.
#| When Claude Code changes its hook mechanism, this file changes; no
#| controller does.
#|
#| The wiring never calls a controller directly.  Every hook runs
#|
#|     321 hook claude_code <controller> <control>
#|
#| which reads the native event, translates it, asks the controller, and
#| answers in Claude Code's terms.  That command line is also how 321
#| recognises its own entries: it replaces and removes those and leaves
#| every other setting and hook alone.

use Do321::JSON;
use Do321::Protocol;
use Do321::Controller;
use Do321::Words;
use Do321::Screen::Look;

constant CLAUDE-HARNESS  is export = 'claude_code';
constant CLAUDE-SETTINGS is export(:DEFAULT, :settings) = '.claude/settings.json';

#| The native event and matcher for a control; an empty list when Claude
#| Code has no place for it.
sub claude-event(Str $control --> List) is export {
    given $control {
        when CTRL-AUTHORITATIVE-CONTEXT { ('SessionStart', 'startup|resume|compact') }
        when CTRL-FILESYSTEM-GUARD      { ('PreToolUse', 'Edit|Write|MultiEdit|NotebookEdit') }
        when CTRL-SHELL-GUARD           { ('PreToolUse', 'Bash') }
        when CTRL-PRE-TOOL              { ('PreToolUse', '') }
        when CTRL-PRE-ACTION            { ('PreToolUse', '') }
        when CTRL-POST-TOOL             { ('PostToolUse', '') }
        when CTRL-POST-ACTION           { ('PostToolUse', '') }
        when CTRL-POST-RUN              { ('Stop', '') }
        default                         { () }
    }
}

#| The glue command for one control.
sub glue-command(Str $self, Str $controller, Str $control --> Str) is export {
    "$self hook {CLAUDE-HARNESS} $controller $control";
}

#| Whether a settings entry is 321's wiring for a controller.  The legacy
#| form (a controller's own hook command written straight into the
#| settings, as `321 hooks install` and iz4 once did) counts for iz4, so
#| an install replaces it instead of running both.
sub ours($entry, Str $controller --> Bool) {
    return False unless $entry ~~ Associative;
    so @($entry<hooks> // []).grep({
        $_ ~~ Associative && ($_<command> // '') ~~ Str
            && ($_<command>.contains(" hook {CLAUDE-HARNESS} $controller ")
                || ($controller eq 'iz4' && so $_<command> ~~ m:P5/(^|[\/ ])iz4 hook (session-start|pre-edit|stop)$/))
    });
}

#| The hook entries for a set of controls, grouped by native event.
#| Controls Claude Code has no event for are left out.
sub claude-entries(Str $self, Str $controller, @controls --> Hash) is export {
    my %h;
    for @controls -> $control {
        my ($event, $matcher) = claude-event($control);
        next without $event;
        my %e = hooks => [
            %( type => 'command', command => glue-command($self, $controller, $control) ),
        ];
        %e<matcher> = $matcher if $matcher ne '';
        %h{$event} = [ |@(%h{$event} // []), %e ];
    }
    %h;
}

sub read-settings(IO::Path $target --> Hash) {
    return %() unless $target.e;
    my $parsed = try parse-json($target.slurp);
    die phrase('controller.the-settings-are-not-a-json-object', file => $target.Str) unless $parsed ~~ Associative;
    %$parsed;
}

sub settings-text($v --> Str) is export { encode-json-pretty($v) ~ "\n" }

#| The status line 321 writes: it re-reads iz4's last result every two
#| seconds, so a check run outside the session shows too.
sub status-line-entry(Str $self --> Hash) is export {
    %(
        type            => 'command',
        command         => "$self hook {CLAUDE-HARNESS} iz4 {STATUS-LINE}",
        refreshInterval => 2,
    );
}

sub status-line-ours($entry --> Bool) is export {
    so $entry ~~ Associative && ($entry<command> // '') ~~ Str
       && $entry<command>.ends-with(" hook {CLAUDE-HARNESS} iz4 {STATUS-LINE}");
}

#| Whether the person set a status line of their own, for every project.
sub own-status-line(--> Bool) {
    my $home = %*ENV<CLAUDE_CONFIG_DIR> ?? %*ENV<CLAUDE_CONFIG_DIR>.IO !! $*HOME.add('.claude');
    so <settings.json settings.local.json>.grep(-> $f {
        my $p = try parse-json($home.add($f).slurp);
        $p ~~ Associative && $p<statusLine>.defined && !status-line-ours($p<statusLine>)
    });
}

#| May the status line be set here: where the line is 321's own already,
#| or where none is set, here or in the person's own settings?
my sub may-set-the-status-line(%settings --> Bool) {
    return True if status-line-ours(%settings<statusLine>);
    return False if %settings<statusLine>.defined;
    not own-status-line();
}

#| Wire a controller into a project's settings for the given controls,
#| keeping every other setting and every hook that is not 321's for this
#| controller.  Returns 'installed', 'updated' or 'unchanged'; dies on a
#| settings file it cannot parse, touching nothing.
sub claude-install(IO::Path $workspace, Str $self, Str $controller, @controls --> Str) is export {
    my $target = $workspace.add(CLAUDE-SETTINGS);
    my %settings = read-settings($target);
    my $before = $target.e ?? canonical(%settings) !! '';
    my %hooks = %settings<hooks> ~~ Associative ?? %(%settings<hooks>) !! %();
    my $had = so %hooks.values.grep({ @($_ // []).grep({ ours($_, $controller) }) });
    for %hooks.keys -> $event {
        my @kept = @(%hooks{$event} // []).grep({ !ours($_, $controller) });
        if @kept { %hooks{$event} = [ |@kept ] }
        else { %hooks{$event}:delete }
    }
    my %add = claude-entries($self, $controller, @controls);
    for %add.keys.sort -> $event { %hooks{$event} = [ |@(%hooks{$event} // []), |@(%add{$event}) ] }
    %settings<hooks> = %hooks;
    # iz4's last result on the status line, where nothing labels it as a
    # warning.  Only where no status line is set, here or in the person's
    # own settings: a project's line would hide theirs.
    %settings<statusLine> = status-line-entry($self) if $controller eq 'iz4' and may-set-the-status-line(%settings);
    return 'unchanged' if $before ne '' and canonical(%settings) eq $before;
    mkdir-p($target.parent);
    $target.spurt(settings-text(%settings));
    $had ?? 'updated' !! 'installed';
}

#| Take only this controller's entries out; 'removed' or 'unchanged'.
sub claude-remove(IO::Path $workspace, Str $controller --> Str) is export {
    my $target = $workspace.add(CLAUDE-SETTINGS);
    return 'unchanged' unless $target.e;
    my %settings = read-settings($target);
    return 'unchanged' unless %settings<hooks> ~~ Associative;
    my %hooks = %(%settings<hooks>);
    my $removed = False;
    for %hooks.keys -> $event {
        my @all = @(%hooks{$event} // []);
        my @kept = @all.grep({ !ours($_, $controller) });
        $removed = True if @kept.elems != @all.elems;
        if @kept { %hooks{$event} = [ |@kept ] }
        else { %hooks{$event}:delete }
    }
    if $controller eq 'iz4' and status-line-ours(%settings<statusLine>) {
        %settings<statusLine>:delete;
        $removed = True;
    }
    return 'unchanged' unless $removed;
    if %hooks { %settings<hooks> = %hooks }
    else { %settings<hooks>:delete }
    $target.spurt(settings-text(%settings));
    'removed';
}

#| What is actually in the settings for a controller: control => 'installed',
#| 'legacy' (an older direct wiring covers that moment) or 'missing'.  A
#| settings file that cannot be parsed has nothing installed.
sub claude-verify(IO::Path $workspace, Str $controller, @controls --> Hash) is export {
    my %state = @controls.map({ $_ => 'missing' });
    my $target = $workspace.add(CLAUDE-SETTINGS);
    return %state unless $target.e;
    my $parsed = try parse-json($target.slurp);
    return %state unless $parsed ~~ Associative;
    return %state unless $parsed<hooks> ~~ Associative;
    my %hooks = %($parsed<hooks>);
    for @controls -> $control {
        my ($event, $matcher) = claude-event($control);
        next without $event;
        %state{$control} = wiring-of($control, $controller, @(%hooks{$event} // []), %state{$control});
    }
    %state;
}

#| How one control is wired among the entries of its native event, from
#| where it stood: 'installed' once 321's own command is there, 'legacy'
#| where only iz4's older direct hook covers it.
my sub wiring-of(Str $control, Str $controller, @entries, Str $was --> Str) {
    my %legacy = CTRL-AUTHORITATIVE-CONTEXT, 'session-start', CTRL-FILESYSTEM-GUARD, 'pre-edit', CTRL-POST-RUN, 'stop';
    my $state = $was;
    for @entries.grep(Associative).map({ |@(.<hooks> // []) }) -> $h {
        next unless $h ~~ Associative;
        next unless ($h<command> // '') ~~ Str;
        my $is-ours = $h<command>.ends-with(" hook {CLAUDE-HARNESS} $controller $control");
        my $is-legacy = $controller eq 'iz4' && (%legacy{$control} // '') ne ''
            && $h<command>.ends-with("iz4 hook {%legacy{$control}}");
        $state = 'installed' if $is-ours;
        $state = 'legacy' if not $is-ours and $state eq 'missing' and $is-legacy;
    }
    $state;
}

# ---------------------------------------------------------------- per run

#| The same wiring as a value for `claude --settings`, so a run 321
#| launches carries its hooks without anything being written into the
#| caller's workspace.
sub claude-run-settings(Str $self, %by-controller --> Str) is export {
    my %hooks;
    for %by-controller.keys.sort -> $controller {
        my %add = claude-entries($self, $controller, @(%by-controller{$controller}));
        for %add.keys.sort -> $event { %hooks{$event} = [ |@(%hooks{$event} // []), |@(%add{$event}) ] }
    }
    %hooks ?? encode-json(%( hooks => %hooks )) !! '';
}

#| The tools a turn may use without changing anything.  Any other tool
#| (Edit, Write, Bash, an agent it delegated to, one 321 has never heard
#| of) counts as able to change files: the answer errs towards asking.
my constant @READ-ONLY-TOOLS = <Read Grep Glob LS WebSearch WebFetch TodoWrite AskUserQuestion ToolSearch
                                ReadNotifications ListAgents SendMessage>;

sub turn-record-uses-tool($rec --> Bool) {
    my $content = ($rec<message> // {})<content> // $rec<content>;
    $content ~~ Positional && so @$content.grep({ $_ ~~ Associative && ($_<type> // '') eq 'tool_use' });
}

#| Whether the turn that is ending (the records since the person's last
#| prompt) used any tool that can change files.  No transcript, or one
#| that cannot be read, is taken as yes: the controller is then asked.
sub claude-turn-may-have-changed(Str $path --> Bool) is export {
    return True if $path eq '';
    return True unless $path.IO.f;
    my @turn;
    for $path.IO.lines -> $line {
        my $rec = try parse-json($line);
        next unless $rec ~~ Associative;
        given record-kind($rec) {
            when 'prompt'    { @turn = () }
            when 'queued'    { @turn = () unless @turn && turn-record-uses-tool(@turn.tail) }
            when 'assistant' { @turn.push($rec) }
        }
    }
    for @turn -> $rec {
        return True if uses-a-changing-tool($rec);
    }
    False;
}

#| What a transcript record is to the turn.  The person's own prompt
#| starts a turn; a tool result is also typed 'user' and does not.  A
#| prompt typed while the assistant was busy arrives as an attachment
#| ('queued'); it starts a turn only if the one before had ended, because
#| one delivered between tool calls joins that turn's work.  The
#| assistant's records are the turn's work.
my sub record-kind($rec --> Str) {
    my $type = ($rec<type> // '').Str;
    return 'prompt'    if $type eq 'user' and is-a-persons-prompt($rec);
    return 'queued'    if $type eq 'attachment' and (($rec<attachment> // {})<type> // '') eq 'queued_command';
    return 'assistant' if $type eq 'assistant';
    '';
}

#| Whether a record typed 'user' is the person's own prompt, and not a
#| tool's result or a note the harness added.
my sub is-a-persons-prompt($rec --> Bool) {
    return False if $rec<toolUseResult> or $rec<isMeta>;
    my $content = ($rec<message> // {})<content> // $rec<content>;
    so $content ~~ Str
        || ($content ~~ Positional && !@$content.grep({ $_ ~~ Associative && ($_<type> // '') eq 'tool_result' }));
}

#| Whether an assistant's record calls a tool that is not read-only.
my sub uses-a-changing-tool($rec --> Bool) {
    my $content = ($rec<message> // {})<content> // $rec<content>;
    return False unless $content ~~ Positional;
    for @$content.grep({ $_ ~~ Associative && ($_<type> // '') eq 'tool_use' }) -> $use {
        return True unless is-in(($use<name> // '').Str, @READ-ONLY-TOOLS);
    }
    False;
}

#| The last thing the assistant said, from a Claude Code transcript (JSON
#| lines): the text a controller needs to look for a report in.
sub claude-last-words(Str $path --> Str) is export {
    return '' if $path eq '';
    return '' unless $path.IO.f;
    my $text = '';
    for $path.IO.lines -> $line {
        my $rec = try parse-json($line);
        next unless $rec ~~ Associative;
        next unless ($rec<type> // '') eq 'assistant';
        my @parts = text-parts(($rec<message> // {})<content> // $rec<content>);
        $text = @parts.join("\n") if @parts.join.trim ne '';
    }
    $text;
}

#| The words in a message's content, which is either text or a list of
#| parts of which some are text.
my sub text-parts($content --> List) {
    return ($content,) if $content ~~ Str;
    return () unless $content ~~ Positional;
    @$content.grep({ $_ ~~ Associative && ($_<type> // '') eq 'text' }).map({ ($_<text> // '').Str }).List;
}

# ------------------------------------------------------------- translation

#| A native Claude Code hook event as a generic action: what is being done
#| to what.  Tools 321 does not know by name are still described, as a
#| tool call with their input, so nothing passes unseen for want of a
#| mapping.
sub claude-action(%native --> Action) is export {
    my $tool = (%native<tool_name> // '').Str;
    my %in = %native<tool_input> ~~ Associative ?? %(%native<tool_input>) !! %();
    my $repo = (%native<cwd> // '').Str;
    my $context = "claude_code tool $tool";
    given $tool {
        when 'Write' {
            Action.new(:operation<write>, :target((%in<file_path> // '').Str),
                :parameters(%( content => (%in<content> // '').Str )), :repository($repo), :$context)
        }
        when 'Edit' {
            Action.new(:operation<edit>, :target((%in<file_path> // '').Str),
                :parameters(%( old => (%in<old_string> // '').Str, new => (%in<new_string> // '').Str )),
                :repository($repo), :$context)
        }
        when 'MultiEdit' {
            Action.new(:operation<edit>, :target((%in<file_path> // '').Str),
                :parameters(%( edits => (%in<edits> // []) )), :repository($repo), :$context)
        }
        when 'NotebookEdit' {
            Action.new(:operation<edit>, :target((%in<notebook_path> // %in<file_path> // '').Str),
                :parameters(%( new => (%in<new_source> // '').Str )), :repository($repo), :$context)
        }
        when 'Bash' {
            Action.new(:operation<execute>, :target<shell>,
                :parameters(%( command => (%in<command> // '').Str )), :repository($repo), :$context)
        }
        when 'WebFetch' {
            Action.new(:operation<fetch>, :target((%in<url> // '').Str),
                :parameters(%( prompt => (%in<prompt> // '').Str )),
                :recipient((%in<url> // '').Str), :repository($repo), :$context)
        }
        default {
            Action.new(:operation<tool>, :target($tool), :parameters(%in), :repository($repo), :$context)
        }
    }
}

#| A line Claude Code shows to the person at the session, whatever the
#| model does with it.
sub claude-system-message(Str $text --> Str) is export { encode-json(%( systemMessage => $text )) ~ "\n" }

#| A verdict in Claude Code's terms: (exit code, stdout, stderr).
#|
#| Before a tool call: a block refuses it (exit 2, the reason to the
#| model).  needs_human asks the person at the session to decide, which is
#| the harness's own approval prompt; in a headless run there is nobody to
#| ask, so it refuses and tells the agent to stop and put the proposal to a
#| person.  A warning lets the call through and says why.  At the end of a
#| turn a block or needs_human refuses the stop, so the agent says what is
#| outstanding instead of ending silently, and a warning is shown to the
#| person.
#|
#| When the controller could not be asked at all (it is missing, crashed,
#| timed out, gave no result), what happens depends on what this control
#| can do, never on convenience:
#|
#|   an ENFORCING control (a guard before a tool call, the check at the
#|   end of a turn) STOPS the thing it guards and says that enforcement
#|   could not be performed.  It never quietly becomes advice.
#|
#|   an ADVISORY control (it can only tell: the context at session start,
#|   a note after a tool, or any control this harness can only advise on)
#|   lets the work through and shows the person a warning that the
#|   controller did NOT check it.
#|
#| :strength is what the harness can do at this control here (enforces or
#| advises); :controller names who was asked, for the message.
sub claude-answer(Str $control, Verdict $v, Bool :$headless = False, Str :$strength = STRENGTH-ENFORCES,
                  Str :$controller = phrase('controller.the-controller-unnamed') --> List) is export {
    my $event = claude-event($control)[0] // '';
    my $who = $controller.uc;
    return answer-unchecked($v, $event, :$strength, :$controller) unless $v.ran;
    given $event {
        when 'PreToolUse' { return answer-before-a-tool($v, $who, :$headless) }
        when 'Stop'       { return answer-at-the-end($v, $who) }
    }
    # After the fact nothing can be stopped; what was found is still shown.
    return (0, claude-system-message(phrase('controller.what-the-controller-found', :$who, reason => $v.reason)), '')
        if $v.result ne RESULT-PASS;
    (0, '', '');
}

#| What a verdict asks or says: its proposal where it has one, its reason otherwise.
my sub why(Verdict $v --> Str) { $v.proposal ne '' ?? $v.proposal !! $v.reason }

#| The check did not run.  Where the harness can stop the work here it
#| does, and says this is not a finding; where it can only tell, the work
#| goes through with a warning that nobody checked it.
my sub answer-unchecked(Verdict $v, Str $event, Str :$strength, Str :$controller --> List) {
    my $who = $controller.uc;
    my $can-stop = $strength eq STRENGTH-ENFORCES && ($event eq 'PreToolUse' || $event eq 'Stop');
    unless $can-stop {
        my $note = phrase('controller.it-was-let-through-unchecked', :$who, reason => $v.reason);
        return (0, claude-system-message($note), "$note\n");
    }
    my $what = $event eq 'Stop'
        ?? phrase('controller.the-turn-may-not-end-unchecked', :$who)
        !! phrase('controller.the-action-was-stopped-unchecked');
    (2,
        '',
        phrase('controller.it-was-stopped-unchecked', :$who, reason => $v.reason, what-to-do => $what, :$controller));
}

#| Before a tool is used: refuse, ask the person, warn, or say nothing.
my sub answer-before-a-tool(Verdict $v, Str $who, Bool :$headless --> List) {
    my $why = why($v);
    given $v.result {
        when RESULT-BLOCK       { return (2, '', "$why\n") }
        when RESULT-NEEDS-HUMAN { return ask-the-person($why, :$headless) }
        when RESULT-WARN {
            my %context = hookEventName => 'PreToolUse', additionalContext => $why;
            my %answer =
                hookSpecificOutput => %context,
                systemMessage      => phrase('controller.the-controller-warns', :$who, reason => $v.reason);
            return (0, encode-json(%answer) ~ "\n", '');
        }
    }
    (0, '', '');
}

#| The harness asks the person, where there is one to ask.
my sub ask-the-person(Str $why, Bool :$headless --> List) {
    my $nobody = phrase('controller.nobody-can-be-asked-from-here');
    return (2, '', "$why\n$nobody\n") if $headless;
    my %ask =
        hookEventName            => 'PreToolUse',
        permissionDecision       => 'ask',
        permissionDecisionReason => $why;
    (0, encode-json(%( hookSpecificOutput => %ask )) ~ "\n", '');
}

#| When the turn ends.
my sub answer-at-the-end(Verdict $v, Str $who --> List) {
    # A refusal is the controller's one line, named as its own, and
    # nothing appended: the harness shows it to the agent as it stands.
    # (A proposal already opens with the controller's name.)
    return (2, '', ($v.proposal ne '' ?? why($v) !! "$who: {why($v)}") ~ "\n") if $v.stops;
    return (0, claude-system-message(phrase('controller.the-controller-warns', :$who, reason => $v.reason)), '')
        if $v.result eq RESULT-WARN;
    # A clean end is quiet: Claude Code shows any line here as a warning
    # ("Stop says:"), and nothing waits on the person.  What held is
    # shown where nothing labels it: the status line and Mission
    # Control, both read from iz4's last result.
    (0, '', '');
}
