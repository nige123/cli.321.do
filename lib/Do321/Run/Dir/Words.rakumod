# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a run's directory says, in its own words: why a directory or a file
# cannot be used, why a run cannot be found by the name a person gave, why
# a request to a run cannot be sent or is not believed, and where a run
# stands.  The sentences live here, apart from the logic that chooses
# them, so they can be read and rewritten as writing:
# lib/Do321/Run/Dir.rakumod decides which one is said, and when.  A
# sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.
unit module Do321::Run::Dir::Words;

# ------------------------------------------------------------ a directory that is not safe

#| The words a refusal of an unsafe directory is known by.  The refusal
#| below says them, and a launch that reads the refusal looks for them:
#| one that has them already says what to do, so it gets no preface.
constant NOT-SAFE-TO-USE is export = 'not safe to use';

#| A directory for control files is a symlink, someone else's or open to
#| others: why, and the remedy where there is one.
sub the-directory-is-not-safe-to-use($dir, $why, Str $remedy --> Str) is export {
    "$dir is {NOT-SAFE-TO-USE}: $why" ~ $remedy;
}

#| The remedy, in one clause, for a directory others may write to.
sub chmod-makes-it-yours-alone($dir --> Str) is export { "; chmod go-w {$dir} makes it yours alone" }

# ------------------------------------------------------------ a file that could not be written

#| The temporary copy of a file could not be put on disk.
sub could-not-write-the-file($file --> Str) is export { "could not write $file" }

#| The new copy of a file could not be renamed over the old one.
sub could-not-replace-the-file($file --> Str) is export { "could not replace $file" }

# ------------------------------------------------------------ a run named by a person

#| Something that is not a ULID was about to name a run's directory.
sub not-a-run-id($id --> Str) is export { "'$id' is not a run id" }

#| What a person typed for a run is neither an id nor the ending of one.
sub not-a-run-id-or-the-end-of-one(Str $name --> Str) is export { "'$name' is not a run id or the end of one" }

#| No run under this home ends in the letters a person gave.
sub no-run-here-ends-in(Str $ending --> Str) is export { "no run here ends in $ending" }

#| More than one run ends in the letters a person gave: the ids to choose from.
sub several-runs-end-in(Int $runs, Str $ending, Str $ids --> Str) is export {
    "$runs runs end in $ending; give more of the id: $ids";
}

# ------------------------------------------------------------ a request that cannot be sent

#| A client asked a run for something that is not one of the kinds an inbox takes.
sub a-run-is-not-asked-to(Str $kind, Str $kinds --> Str) is export {
    "a run can be asked to $kinds; not '$kind'";
}

#| A steer or a clarify was sent with nothing said.
sub the-request-needs-words(Str $kind --> Str) is export { "a $kind needs words" }

#| The run's host has not made its inbox yet.
sub the-run-has-no-inbox($run-id --> Str) is export { "run $run-id has no inbox; it has not started" }

#| The same directive id was sent a second time.
sub the-directive-was-already-sent($id --> Str) is export { "directive $id was already sent" }

#| The directive was written and could not be moved into the run's inbox.
sub could-not-deliver-the-directive($id, $run-id --> Str) is export { "could not deliver $id to run $run-id" }

# ------------------------------------------------------------ a request the host does not believe

#| The file in the inbox is not a JSON object.
constant THE-REQUEST-IS-NOT-A-JSON-OBJECT is export = 'it is not a JSON object';

#| The request does not carry the directive schema.
sub its-schema-is-not(Str $schema --> Str) is export { "its schema is not $schema" }

#| The directive id inside the request is not the one its file is named for.
constant ITS-ID-DOES-NOT-MATCH-ITS-FILE-NAME is export = 'its id does not match its file name';

#| The request names another run, or none.
sub it-is-addressed-to-another-run($the-run-it-names, $this-run --> Str) is export {
    "it is addressed to run {$the-run-it-names // 'none'}, not $this-run";
}

#| The request asks for a kind of thing no inbox carries.
sub a-run-is-not-asked-that-through-its-inbox($kind --> Str) is export {
    "a run cannot be asked to '$kind' through its inbox";
}

#| A steer or a clarify arrived with nothing said.
constant A-STEER-NEEDS-WORDS is export = 'a steer needs words';

# ------------------------------------------------------------ where a run stands, and why

#| It was launched moments ago and no host has said who it is.
constant THE-HOST-HAS-NOT-STARTED-YET is export = 'the host has not started yet';

#| It was launched long enough ago, and no host ever said who it is.
constant NO-HOST-EVER-STARTED-FOR-IT is export = 'no host ever started for it';

#| Its host is the very process it recorded, and the run waits behind others.
sub the-host-is-alive-and-waits-its-turn($pid --> Str) is export { "host $pid is alive and waits its turn" }

#| Its host is the very process it recorded.
sub the-host-is-alive($pid --> Str) is export { "host $pid is alive" }

#| The host it recorded belongs to an earlier boot of this machine.
constant THE-MACHINE-RESTARTED-SINCE-IT-BEGAN is export = 'the machine restarted since it began';

#| The host it recorded is no longer a process.
sub the-host-is-gone($pid --> Str) is export { "host $pid is gone" }

#| Why a run is lost: what became of its host, and that no receipt was left.
sub and-left-no-receipt(Str $what-became-of-the-host --> Str) is export {
    "$what-became-of-the-host and left no receipt";
}

#| How a run is known to have ended, when its receipt says so.
constant KNOWN-BY-THE-RECEIPT is export = 'the receipt';

#| The same, where the host died before it could sweep up after the run.
constant THE-RECEIPT-BUT-ITS-HOST-DIED-FIRST is export =
    'the receipt; its host died before checking for anything left running';
