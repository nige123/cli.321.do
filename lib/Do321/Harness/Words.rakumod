# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the harness adapters say, in their own words: what a harness is,
# why it cannot be given a piece of work, what went wrong in an attempt and
# how the attempt ended.  The sentences live here, apart from the logic
# that chooses them, so they can be read and rewritten as writing.  Four
# adapters speak them and each decides which one is said, and when:
# lib/Do321/Harness/ACP.rakumod (every agent driven through the Agent
# Client Protocol), lib/Do321/Harness/Command.rakumod (a command that takes
# a prompt and prints its answer), lib/Do321/Harness/Codex.rakumod and
# lib/Do321/Harness/Pi.rakumod.  A sentence with something in it is a sub
# named for the moment it is said; a sentence that never changes is a
# constant.  "NAME is not on PATH" stays with the adapters: the harness
# options look for those words in a reason.
unit module Do321::Harness::Words;

# ------------------------------------------------------------ what a harness is, in a line

#| A harness driven through the Agent Client Protocol that says nothing
#| more of itself: whether its own configuration holds it to a list of tools.
sub through-the-agent-client-protocol(Bool :$held --> Str) is export {
    'through the Agent Client Protocol; ' ~ ($held
        ?? 'held to a list of tools by its own configuration, with no sandbox'
        !! 'it shows its tools, and nothing holds it to a list of them');
}

#| GitHub Copilot CLI, which is held by its flags rather than a configuration.
constant WHAT-COPILOT-IS is export = 'GitHub Copilot CLI, through the Agent Client Protocol; '
    ~ 'held to a list of tools by the flags it is started with, with no sandbox asked of it';

#| Codex.
constant WHAT-CODEX-IS is export = 'OpenAI Codex; held by a permission profile, with no network to grant';

#| Pi.
constant WHAT-PI-IS is export = 'the Pi coding agent; held to a list of tools, with no sandbox';

# ------------------------------------------------------------ installed, and still it cannot run

#| Codex is here and nobody has logged it in: every turn would fail at the provider.
constant NOT-LOGGED-IN is export = 'not logged in';

#| OpenCode reaches no provider anyone signed it in to, and how to sign it in.
constant OPENCODE-IS-NOT-SIGNED-IN is export = 'not signed in to any provider (run opencode auth login)';

#| Pi lists no models, and how to sign it in.
constant PI-IS-NOT-SIGNED-IN is export = 'not signed in to any provider (run pi, then /login)';

# ------------------------------------------------------------ why it cannot hold a set of grants

#| A grant the harness has no tool for, so it cannot be held to the grants.
sub it-has-no-tool-for($capability --> Str) is export { "it has no tool for $capability" }

#| A grant Codex's profile knows nothing of.
sub it-has-no-way-to-hold($capability --> Str) is export { "it has no way to hold $capability" }

#| net.fetch is granted, and Codex's sandbox has no network to give.
constant ITS-SANDBOX-HAS-NO-NETWORK is export = 'its sandbox has no network to grant, and net.fetch is granted';

#| Files are granted without a shell, and Codex reads files only through one.
constant IT-READS-ONLY-THROUGH-ITS-SHELL is export =
    'it reads files only through its shell, and shell.run is not granted';

#| Why Gemini CLI's own means would not hold on this machine: the machine
#| has a policy directory that replaces the one 321 names.
sub the-machine-has-policies-of-its-own($directory --> Str) is export {
    "$directory holds policies of the machine's own, which replace the ones 321 would give a run";
}

#| What Gemini CLI tells the agent when it reaches for a tool outside the
#| list: the denial 321 writes into its policy file.
constant NO-SUCH-TOOL-FOR-THIS-RUN is export = '321 gave this run no such tool';

# ------------------------------------------------------------ an adapter that leaves something unsaid

#| A new adapter left out one of the things only its author knows (its
#| name, its command, its arguments).
sub an-adapter-must-say-its(Str $what --> Str) is export { "a harness adapter must say its $what" }

# ------------------------------------------------------------ a conversation through the protocol

#| How an agent is spoken of when the conversation was given no name for it.
constant AN-AGENT-WITH-NO-NAME is export = 'the agent';

# The three things 321 asks of an agent, as a refusal names them.  The
# conversation also remembers each request by these words, so the same
# constant marks the request and reads the answer.

#| The first request: that the agent say which protocol it speaks.
constant ASKED-TO-INITIALIZE is export = 'initialize';

#| The second: a session to work in.
constant ASKED-FOR-A-NEW-SESSION is export = 'a new session';

#| The third, and any asking again: the prompt itself.
constant ASKED-THE-PROMPT is export = 'the prompt';

#| An agent's error that carried no words of its own.
constant AN-ERROR-WITH-NO-MESSAGE is export = 'an error with no message';

#| The agent refused because nobody has signed it in, and what to do.
sub is-not-signed-in(Str $label, Str $said --> Str) is export {
    "$label is not signed in ($said); sign in with $label itself, then run this again";
}

#| The agent refused something 321 asked, for any other reason.
sub refused-what-was-asked(Str $label, Str $what, Str $said --> Str) is export {
    "$label refused $what: $said";
}

#| The agent speaks a version of the protocol this 321 does not.
sub speaks-another-version(Str $label, $theirs, $ours --> Str) is export {
    "$label speaks version $theirs of the protocol and this 321 speaks $ours";
}

#| The agent answered a request for a session without naming one.
sub opened-no-session(Str $label --> Str) is export { "$label opened no session" }

#| The agent asked 321 for a service (a file, a terminal) 321 never offered:
#| the error it is sent back.
sub does-not-provide(Str $method --> Str) is export { "321 does not provide $method" }

#| Why a tool the agent asked permission for was refused: on the denied event.
constant NO-GRANT-COVERS-IT is export = 'no grant covers it';

#| A tool the grants do cover, where the agent offered no once-only yes to pick.
sub offered-no-way-to-allow-it-once(Str $kind, Str $title --> Str) is export {
    "$kind: $title (it offered no way to allow it once)";
}

# ------------------------------------------------------------ the result document, asked for once more

#| The notice a person sees when the last message was not the document.
sub not-the-document-asking-once-more(Str $problem --> Str) is export {
    "the result was not the document asked for ($problem); asking once more";
}

#| What the agent is told then, in the same conversation: what was wrong,
#| and the shape to reply in.
sub reply-with-the-document-alone(Str $problem, Str $schema --> Str) is export {
    "Your last message was not the result document: $problem. "
        ~ "Reply with the JSON document alone, nothing before or after it, in this shape:\n$schema";
}

# ------------------------------------------------------------ an attempt that never began

#| What holds the harness to its grants could not be written, so the
#| harness was not started unheld.  $why is the error's own words, or
#| undefined when there were none.
sub its-configuration-could-not-be-written(Str $harness, $why --> Str) is export {
    "$harness: its configuration for this run could not be written" ~ ($why.defined ?? ": $why" !! '');
}

#| The harness's process could not be started.
sub process-did-not-start(Str $harness, $why --> Str) is export { "$harness: process did not start: $why" }

# ------------------------------------------------------------ how an attempt ended

#| The summary of a run stopped before the agent gave one.
constant STOPPED-BEFORE-THE-HARNESS-FINISHED is export = 'stopped before the harness finished';

#| A harness said it failed and gave no reason.
constant THE-HARNESS-REPORTED-A-FAILURE is export = 'the harness reported a failure';

#| Codex said a turn failed and gave no reason.
constant THE-TURN-FAILED is export = 'the turn failed';

#| Pi said the model call failed and gave no reason.
constant THE-MODEL-CALL-FAILED is export = 'the model call failed';

#| The agent was seen using a tool outside its grants, and the attempt was ended for it.
sub used-a-tool-no-grant-covers(Str $harness, Str $tool --> Str) is export {
    "$harness: the agent used a tool no grant covers ($tool); the attempt was ended";
}

#| The harness's process ended badly: its exit code and the end of what it
#| wrote to standard error.
sub exited-with($exit, Str $its-last-words --> Str) is export { "exit $exit: " ~ $its-last-words }

#| An agent on the protocol went away, exit 0, with its turn unfinished.
constant LEFT-BEFORE-FINISHING-ITS-TURN is export = 'the harness left before finishing its turn';

#| A command exited 0 and never said its turn was over.
constant EXITED-WITHOUT-FINISHING-ITS-TURN is export = 'the harness exited without finishing its turn';

#| The agent's turn ended for a reason other than being finished.
sub the-turn-ended-otherwise(Str $harness, Str $stop-reason --> Str) is export {
    "$harness: the turn ended as '{$stop-reason || 'nothing'}', not as finished";
}

#| The last message was still not the result document.
sub no-result-document(Str $harness, Str $problem, Bool :$asked-twice --> Str) is export {
    "$harness: no result document: $problem" ~ ($asked-twice ?? ', asked for twice' !! '');
}
