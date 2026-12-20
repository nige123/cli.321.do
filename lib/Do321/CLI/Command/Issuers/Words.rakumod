# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 issuers' says, in its own words.  The sentences live here, apart
# from the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/CLI/Command/Issuers.rakumod decides which one is said,
# and when.  A sentence with something in it is a sub named for the moment
# it is said; a sentence that never changes is a constant.  The commands a
# person is shown to type stay beside the logic that knows them.
unit module Do321::CLI::Command::Issuers::Words;

use Do321::Screen::Look;

# ------------------------------------------------------------ which command

#| The word after 'issuers' is none of the seven.
sub not-an-issuers-command($word --> Str) is export {
    "it is list, trust, refresh, key, forget, suspend or resume, not '$word'";
}

# ------------------------------------------------------------ the remedies said in more than one place

#| The advice when the issuer named is not one trusted here.
constant SEE-THE-ISSUERS-TRUSTED-HERE is export = 'see the issuers trusted here';

# ------------------------------------------------------------ the list

#| The title of the list: how many issuers are trusted, or that none is.
sub how-many-are-trusted($issuers --> Str) is export {
    $issuers ?? many-of($issuers, 'issuer') !! 'none trusted';
}

#| Said in place of an empty list: what trusting an issuer would do, on
#| two lines as the screen breaks them.
constant WHAT-TRUSTING-AN-ISSUER-DOES is export = (
    'Work a system issues runs as issued, and joins no Terrain here unless a person links it. '
        ~ 'Trust an issuer once',
    'and its signed work keeps its own operations here, each reference to one, without asking again. '
        ~ 'It grants nothing.',
);

#| The next step under it.
constant TRUST-ONE is export = 'trust one';

#| The keys an issuer's work is verified with today: how many, and their ids.
sub its-live-keys($count, $key-ids --> Str) is export { "{many-of($count, 'key')} ($key-ids)" }

#| Said after an issuer's keys when unsigned work naming it is refused.
constant SIGNATURES-REQUIRED is export = ', signatures required';

#| One issuer on the list: its mark, name, keys, state and since when.
sub an-issuer-on-the-list($mark, $name, $keys, $state, $since --> Str) is export {
    "  $mark $name  $keys  $state, since $since";
}

#| Under an issuer: a key of its that is revoked, and when.
sub a-key-of-its-revoked($key-id, $at --> Str) is export { "      key $key-id revoked, $at" }

#| Under an issuer: a key it offers, who endorsed it, and how to accept it.
sub a-key-it-offers($key-id, $endorsed-by, $issuer --> Str) is export {
    "      key $key-id offered, endorsed by $endorsed-by: 321 issuers key $issuer --accept $key-id";
}

#| A place an issuer's work may join that is no one place.
constant ANY-REPOSITORY is export = 'any repository';

#| Under an issuer: which references of its join operations, and where.
sub where-its-work-joins($ref-kind, $where --> Str) is export {
    "      its $ref-kind references join operations of their own in: $where";
}

#| Under an issuer trusted with no kind of reference to join by.
constant TRUSTED-FOR-SIGNATURES-ONLY is export
    = '      trusted for signatures only: its work joins no operation of itself';

#| The next step under the list.
constant STOP-ONE-AND-KEEP-IT is export = 'stop one bringing work in, keeping it';

# ------------------------------------------------------------ trusting an issuer

#| 'trust' was typed without a name or without --key.
constant SAY-THE-ISSUER-AND-ITS-KEY is export = 'say the issuer and its public key';

#| Said inside the first sentence when signatures are required of it.
constant UNSIGNED-WORK-IS-REFUSED is export
    = '; work naming it that comes unsigned, or whose signature fails, is refused';

#| The issuer is trusted: by which key, and what is refused, if anything.
sub trusted-by-key($key-id, $refused --> Str) is export { "{glyph('yes')} Trusted, by key {$key-id}$refused." }

#| What follows on the same line when its work joins by a kind of
#| reference; it runs on into JOINED-AFTER-THAT on the next line.
sub its-work-keeps-an-operation($name, $kind --> Str) is export {
    " Work $name signs, with a $kind reference, now keeps an operation of its own here, made the first time and";
}

#| The second line of that sentence.
constant JOINED-AFTER-THAT is export
    = 'joined after that, told what earlier work on it found. Nothing else is joined, and it grants nothing.';

#| What follows on the same line when it is trusted for signatures only.
constant ITS-SIGNATURES-ARE-CHECKED is export
    = " Its signatures are checked; its work joins no operation of itself.";

#| The issuer was trusted already, and this trust takes the place of that.
constant IT-WAS-TRUSTED-BEFORE is export = "It was trusted before; that trust, and its keys, are replaced.";

#| The next step once an issuer is trusted.
constant SEE-WHAT-WORK-IT-BROUGHT-IN is export = 'see what work it has brought in';

# ------------------------------------------------------------ changing a key

#| 'key' was typed without a name, or with nothing to do to a key.
constant SAY-THE-ISSUER-AND-THE-KEY-CHANGE is export
    = 'say the issuer, and --add a key, --accept a key it offers, or --revoke a key id';

#| A key is revoked, and what that means from now on.
sub the-key-is-revoked($key-id --> Str) is export {
    "Revoked. Work signed with key $key-id is refused from now on, and the key is never trusted again.";
}

#| A key is added, or one the issuer offered is accepted: it verifies
#| beside the others.
sub the-key-now-verifies(Bool :$accepted --> Str) is export {
    ($accepted ?? 'Accepted. ' !! 'Added. ')
        ~ 'Work signed with it now joins as work signed with the others does; '
        ~ 'the others keep verifying until revoked.';
}

# ------------------------------------------------------------ refreshing from a key document

#| 'refresh' was typed without a name or without --from.
constant SAY-THE-ISSUER-AND-ITS-KEY-DOCUMENT is export
    = "say the issuer, and --from the file of its key document (or - to read it)";

#| What --from named did not hold a key document.
sub it-is-not-a-key-document($from --> Str) is export { "$from is not a key document" }

# what the key document changed here, a line a key

#| The document revokes a key trusted here.
sub a-key-revoked-by-its-issuer($key-id --> Str) is export {
    "  ✕ key $key-id revoked: work signed with it is refused from now on";
}

#| The document offers a new key, endorsed by one trusted here.
sub a-key-offered-and-endorsed($key-id --> Str) is export {
    "  ? key $key-id is offered, endorsed by a key you trust: nothing signed with it joins until you accept it";
}

#| The document shows a new key that nothing trusted here endorses.
sub a-key-appears-unendorsed($key-id, $issuer --> Str) is export {
    "  ? key $key-id appears, not endorsed: compare its fingerprint with what $issuer shows you before adding it";
}

#| The document ends a key's life sooner than was known here.
sub a-key-now-ends-sooner($key-id, $issuer --> Str) is export { "  · key $key-id now ends sooner, as $issuer says" }

#| Something in the document whose signatures did not hold.
sub its-signatures-did-not-hold($what --> Str) is export {
    "  ? {$what}: its signatures did not hold, and nothing came of it";
}

#| The document changed nothing here.
sub the-keys-are-up-to-date(--> Str) is export { "{glyph('yes')} Up to date: no key revoked, offered or new." }

#| The next step when the document offered a key.
constant TRUST-THE-KEY-IT-OFFERS is export = 'trust the key it offers';

# ------------------------------------------------------------ forgetting, suspending and resuming

#| 'forget', 'suspend' or 'resume' was typed with no name after it.
constant SAY-THE-ISSUER is export = 'say the issuer';

#| The issuer is forgotten: what its work does from now on.
constant NOW-FORGOTTEN is export
    = 'Forgotten. Its work runs as issued and joins nothing here of itself. '
        ~ 'The operations it made, and their reports, stay.';

#| The issuer is suspended, and its trust kept.
constant ISSUER-NOW-SUSPENDED is export
    = 'Suspended. Its work joins nothing here until you resume it; the trust is kept.';

#| The issuer is resumed.
constant ISSUER-NOW-RESUMED is export = 'Resumed. Its signed work joins its operations here again.';
