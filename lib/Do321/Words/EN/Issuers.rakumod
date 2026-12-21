# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Issuers;

# What 321 says under the key 'issuers.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== issuers.command ====================

    # ---- which command

    # The word after 'issuers' is none of the seven.
    'issuers.command.not-an-issuers-command' =>
        'it is list, trust, refresh, key, forget, suspend or resume, not \'{word}\'',

    # ---- the remedies said in more than one place

    # The advice when the issuer named is not one trusted here.
    'issuers.command.see-the-issuers-trusted-here' =>
        'see the issuers trusted here',

    # ---- the list

    # The title of the list: how many issuers are trusted, or that none is.
    'issuers.command.how-many-are-trusted' => %(
        zero  => 'none trusted',
        one   => '{n} issuer',
        other => '{n} issuers',
    ),

    # Said in place of an empty list: what trusting an issuer would do, on
    # two lines as the screen breaks them.
    'issuers.command.what-trusting-an-issuer-does' => (
        'Work a system issues runs as issued, and joins no Terrain here unless a person links it. Trust'
            ~ ' an issuer once',
        'and its signed work keeps its own operations here, each reference to one, without asking again.'
            ~ ' It grants nothing.',
    ),

    # The next step under it.
    'issuers.command.trust-one' =>
        'trust one',

    # The keys an issuer's work is verified with today: how many, and their ids.
    'issuers.command.its-live-keys' => %(
        one   => '{n} key ({key-ids})',
        other => '{n} keys ({key-ids})',
    ),

    # Said after an issuer's keys when unsigned work naming it is refused.
    'issuers.command.signatures-required' =>
        ', signatures required',

    # One issuer on the list: its mark, name, keys, state and since when.
    'issuers.command.an-issuer-on-the-list' =>
        '  {mark} {name}  {keys}  {state}, since {since}',

    # Under an issuer: a key of its that is revoked, and when.
    'issuers.command.a-key-of-its-revoked' =>
        '      key {key-id} revoked, {at}',

    # Under an issuer: a key it offers, who endorsed it, and how to accept it.
    'issuers.command.a-key-it-offers' =>
        '      key {key-id} offered, endorsed by {endorsed-by}: 321 issuers key {issuer} --accept {key-id}',

    # A place an issuer's work may join that is no one place.
    'issuers.command.any-repository' =>
        'any repository',

    # Under an issuer: which references of its join operations, and where.
    'issuers.command.where-its-work-joins' =>
        '      its {ref-kind} references join operations of their own in: {where}',

    # The next step under the list.
    'issuers.command.stop-one-and-keep-it' =>
        'stop one bringing work in, keeping it',

    # ---- trusting an issuer

    # 'trust' was typed without a name or without --key.
    'issuers.command.say-the-issuer-and-its-key' =>
        'say the issuer and its public key',

    # What follows on the same line when its work joins by a kind of
    # reference; it runs on into JOINED-AFTER-THAT on the next line.
    'issuers.command.its-work-keeps-an-operation' =>
        ' Work {name} signs, with a {kind} reference, now keeps an operation of its own here, made the'
            ~ ' first time and',

    # The issuer was trusted already, and this trust takes the place of that.
    'issuers.command.it-was-trusted-before' =>
        'It was trusted before; that trust, and its keys, are replaced.',

    # The next step once an issuer is trusted.
    'issuers.command.see-what-work-it-brought-in' =>
        'see what work it has brought in',

    # ---- changing a key

    # A key is revoked, and what that means from now on.
    'issuers.command.the-key-is-revoked' =>
        'Revoked. Work signed with key {key-id} is refused from now on, and the key is never trusted again.',

    # A key is added, or one the issuer offered is accepted: it verifies
    # beside the others.
    'issuers.command.the-key-now-verifies.accepted' =>
        'Accepted. Work signed with it now joins as work signed with the others does; the others keep'
            ~ ' verifying until revoked.',

    # A key is added, or one the issuer offered is accepted: it verifies
    # beside the others.
    'issuers.command.the-key-now-verifies.not-accepted' =>
        'Added. Work signed with it now joins as work signed with the others does; the others keep'
            ~ ' verifying until revoked.',

    # ---- refreshing from a key document

    # What --from named did not hold a key document.
    'issuers.command.it-is-not-a-key-document' =>
        '{from} is not a key document',

    # The document revokes a key trusted here.
    'issuers.command.a-key-revoked-by-its-issuer' =>
        '  ✕ key {key-id} revoked: work signed with it is refused from now on',

    # The document offers a new key, endorsed by one trusted here.
    'issuers.command.a-key-offered-and-endorsed' =>
        '  ? key {key-id} is offered, endorsed by a key you trust: nothing signed with it joins until you'
            ~ ' accept it',

    # The document shows a new key that nothing trusted here endorses.
    'issuers.command.a-key-appears-unendorsed' =>
        '  ? key {key-id} appears, not endorsed: compare its fingerprint with what {issuer} shows you'
            ~ ' before adding it',

    # The document ends a key's life sooner than was known here.
    'issuers.command.a-key-now-ends-sooner' =>
        '  · key {key-id} now ends sooner, as {issuer} says',

    # Something in the document whose signatures did not hold.
    'issuers.command.its-signatures-did-not-hold' =>
        '  ? {what}: its signatures did not hold, and nothing came of it',

    # The next step when the document offered a key.
    'issuers.command.trust-the-key-it-offers' =>
        'trust the key it offers',

    # ---- forgetting, suspending and resuming

    # 'forget', 'suspend' or 'resume' was typed with no name after it.
    'issuers.command.say-the-issuer' =>
        'say the issuer',

    # The issuer is resumed.
    'issuers.command.issuer-now-resumed' =>
        'Resumed. Its signed work joins its operations here again.',

    # ---- trusting an issuer

    # The issuer is trusted: by which key, and what is refused, if anything.
    'issuers.command.trusted-by-key' =>
        '{mark} Trusted, by key {key-id}{refused}.',

    # ---- refreshing from a key document

    # The document changed nothing here.
    'issuers.command.the-keys-are-up-to-date' =>
        '{mark} Up to date: no key revoked, offered or new.',

    # ---- the list

    # Under an issuer trusted with no kind of reference to join by.
    'issuers.command.trusted-for-signatures-only' =>
        '      trusted for signatures only: its work joins no operation of itself',

    # ---- trusting an issuer

    # Said inside the first sentence when signatures are required of it.
    'issuers.command.unsigned-work-is-refused' =>
        '; work naming it that comes unsigned, or whose signature fails, is refused',

    # The second line of that sentence.
    'issuers.command.joined-after-that' =>
        'joined after that, told what earlier work on it found. Nothing else is joined, and it grants nothing.',

    # What follows on the same line when it is trusted for signatures only.
    'issuers.command.its-signatures-are-checked' =>
        ' Its signatures are checked; its work joins no operation of itself.',

    # ---- changing a key

    # 'key' was typed without a name, or with nothing to do to a key.
    'issuers.command.say-the-issuer-and-the-key-change' =>
        'say the issuer, and --add a key, --accept a key it offers, or --revoke a key id',

    # ---- refreshing from a key document

    # 'refresh' was typed without a name or without --from.
    'issuers.command.say-the-issuer-and-its-key-document' =>
        'say the issuer, and --from the file of its key document (or - to read it)',

    # ---- forgetting, suspending and resuming

    # The issuer is forgotten: what its work does from now on.
    'issuers.command.now-forgotten' =>
        'Forgotten. Its work runs as issued and joins nothing here of itself. The operations it made, and'
            ~ ' their reports, stay.',

    # The issuer is suspended, and its trust kept.
    'issuers.command.issuer-now-suspended' =>
        'Suspended. Its work joins nothing here until you resume it; the trust is kept.',

    # ==================== issuers ====================

    # ---- trusting an issuer

    # The name given for an issuer holds something a name may not.
    'issuers.not-an-issuers-name' =>
        '\'{name}\' is not an issuer\'s name: letters, digits, dots and dashes',

    # The key given with an issuer cannot be read as a key.
    'issuers.issuers-key-is-not-a-public-key' =>
        'the key for {name} is not an Ed25519 public key in base64: {why}',

    # The kind of work reference given holds something a kind may not.
    'issuers.not-a-reference-kind' =>
        '\'{ref-kind}\' is not a reference kind',

    # A key revoked here is offered again: revoked is for good.
    'issuers.a-revoked-key-is-not-trusted-again' =>
        'key {key-id} was revoked here; a revoked key is not trusted again',

    # The end of a key's life was given as something that is not a time.
    'issuers.not-a-time' =>
        '\'{valid-until}\' is not a time',

    # A reference kind was given and no place for the work to join.
    'issuers.say-where-its-work-may-join' =>
        'say where its work may join: --place DIR (again for more), or --place any',

    # ---- an issuer that is not here

    # Something was asked of an issuer nobody trusted on this machine.
    'issuers.no-issuer-called' =>
        'no issuer called \'{name}\' is trusted here',

    # An issuer can be made active or suspended, and nothing else.
    'issuers.an-issuer-is-one-of' =>
        'an issuer is {states}',

    # ---- an issuer's keys

    # A person accepts a key the issuer never offered here.
    'issuers.issuer-offers-no-such-key' =>
        '{name} offers no key {accept} here: 321 issuers refresh {name} --from FILE shows what it offers',

    # The key to add cannot be read as a key.
    'issuers.that-is-not-a-public-key' =>
        'that is not an Ed25519 public key in base64: {why}',

    # The key to revoke is not one held for the issuer.
    'issuers.issuer-has-no-such-key' =>
        '{name} has no key {revoke} here',

    # ---- who revoked a key, as its record says

    # A person revoked it at this machine.
    'issuers.revoked-by-a-person' =>
        'a person',

    # The issuer's key document carried a signed revocation that held.
    'issuers.revoked-by-the-issuer-signed' =>
        'the issuer, signed',

    # The issuer's key list only marks it revoked: taken, since it narrows
    # trust, and recorded as having come unsigned.
    'issuers.revoked-by-the-issuers-key-list' =>
        'the issuer, unsigned: its key list marks it revoked',

    # ---- reading an issuer's key document

    # The document handed over is some other issuer's.
    'issuers.not-that-issuers-key-document' =>
        'this is {whose}\'s key document, not that of {name}',

    # Whose it is, where the document names no issuer.
    'issuers.not-that-issuers-key-document.nobody' =>
        'nobody',

    # A revocation in the document whose signatures do not hold: it changed nothing.
    'issuers.revocation-that-did-not-verify' =>
        'revocation of {id}',

    # An endorsement of a new key that no key trusted now signed: nothing is offered.
    'issuers.endorsement-that-did-not-verify' =>
        'endorsement of {id}',

    # ---- who signed a package, or why not

    # The package names an issuer nobody trusted here: it is told nothing.
    'issuers.issued-by-one-not-trusted-here' =>
        'the package says it was issued by \'{said}\', which is not trusted here (321 issuers)',

    # The issuer is trusted and suspended: the package is told nothing.
    'issuers.issuer-is-suspended-here' =>
        'issuer {said} is suspended here',

    # The signature is framed some way other than 321's own.
    'issuers.signature-is-not-in-the-form' =>
        'its signature is not in the form {protocol}',

    # The signature was made some way other than ed25519.
    'issuers.its-signature-is-not-ed25519' =>
        'its signature is not ed25519',

    # The signature is by a key not held for the issuer it names.
    'issuers.signed-with-a-key-not-trusted-here' =>
        'it is signed with key {key-id}, which is not trusted here for {said}',

    # The signature is by a key that was revoked.
    'issuers.signed-with-a-revoked-key' =>
        'it is signed with key {key-id}, which was revoked here',

    # The signature is by a key past the end of its life: how to bring the keys up to date.
    'issuers.signed-with-a-key-whose-life-ended' =>
        'it is signed with key {key-id}, whose life ended at {valid-until}: 321 issuers refresh {said}'
            ~ ' --from FILE brings its keys up to date',

    # The signature's value cannot be decoded.
    'issuers.its-signature-value-is-not-base64' =>
        'its signature value is not base64',

    # The signature was checked against the issuer's key and does not hold.
    'issuers.its-signature-does-not-hold-for' =>
        'its signature does not hold for {said}',
;

#| The English catalogue of the part 'issuers': each key, and its words.
sub issuers-in-english(--> Hash) is export { %in-english }
