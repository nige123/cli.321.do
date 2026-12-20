# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the store of operations says, in its own words: why an operation, a
# step or a report is refused, why an address names nothing, what a look
# over the store found, and why a work reference joins no operation.  The
# sentences live here, apart from the logic that chooses them, so they can
# be read and rewritten as writing: lib/Do321/Operations.rakumod and
# lib/Do321/Operations/WorkLinks.rakumod decide which one is said, and
# when, and lib/Do321/Operations/Sweep.rakumod says a few of them of its
# digests.  A sentence with something in it is a sub named for the moment
# it is said; a sentence that never changes is a constant.  The lists a
# sentence recites (the kinds, the bases, the parts) stay with the logic
# that checks against them, and are handed in.
unit module Do321::Operations::Words;

# ------------------------------------------------------------ an operation

#| Asked of a directory that is in no repository: there is nowhere to keep one.
constant AN-OPERATION-LIVES-IN-A-REPOSITORY is export =
    'an operation lives in a repository, and this directory is in none';

#| The name given for a new operation is not a label.
sub not-an-operation-name(Str $name --> Str) is export {
    "'$name' is not an operation name: lower-case letters, digits and hyphens, "
        ~ "starting with a letter, 2 to 48";
}

#| The kind given for a new operation is none of the kinds there are.
sub not-an-operation-kind(@kinds, Str $kind --> Str) is export {
    "an operation is {@kinds.join(' or ')}, not '$kind'";
}

#| A personal operation was asked for, and no agent was named for it.
constant A-PERSONAL-OPERATION-NAMES-ITS-AGENT is export = 'a personal operation names the agent it is for';

#| The name is taken: a name is for life and is never given again.
sub already-an-operation-here(Str $name, Str $address --> Str) is export {
    "'$name' is already an operation here, as $address";
}

#| Something was asked of an operation this place does not have.
sub no-operation-called($name --> Str) is export { "there is no operation called '$name' here" }

# ------------------------------------------------------------ a step

#| A new step came with no objective.
constant A-STEP-SAYS-WHAT-IT-IS-FOR is export = 'a step says what it is for';

#| Something was asked of a step its operation does not have.
sub no-step-at(Str $address --> Str) is export { "there is no step $address here" }

# ------------------------------------------------------------ a report being shaped

#| Each of these is one reason a report as written is not yet a report.
#| They are gathered and said together, joined by '; '.
constant A-REPORT-HAS-A-HEADLINE is export = 'a report has a headline';

#| A finding gave a basis that is none of the bases there are.
sub not-a-basis-for-a-finding(@bases, $basis --> Str) is export {
    "a finding's basis is {@bases.join(', ')}, not '$basis'";
}

#| A link said how it stands to the other report in a word that is no relation.
sub not-a-relation-for-a-link(@relations, Str $relation --> Str) is export {
    "a link is {@relations.join(', ')}, not '$relation'";
}

#| A link's address names nothing here: the reason the address gave, after
#| which link it was.
sub a-link-names-nothing(Str $relation, $why --> Str) is export { "a $relation link: $why" }

#| A link's address names something here that is not a report.
sub a-link-points-at-no-report(Str $relation, $kind, $address --> Str) is export {
    "a $relation link points at a report, not a $kind ($address)";
}

#| A digest the report names cannot be kept with it, and why.
sub a-digest-it-names-cannot-be-kept($why --> Str) is export { "a digest it names: $why" }

#| That why, when the address names something that is not a digest.
sub it-is-not-a-digest(Str $address, $kind --> Str) is export { "$address is a $kind, not a digest" }

#| The report says whose word it is in a word that is none of the writers.
sub not-a-writer-of-reports($kind --> Str) is export {
    "a report is written by an agent, a person or the runtime, not '$kind'";
}

# ------------------------------------------------------------ a report a run leaves

#| The headline of a run's report when its summary gave no line to use.
sub the-run-and-how-it-ended($run-id, $status --> Str) is export { "run $run-id $status" }

#| A report was asked of a run that has not ended.
sub the-run-has-no-receipt-yet($run-id --> Str) is export {
    "run $run-id has no receipt yet: a report is left once it ends";
}

# ------------------------------------------------------------ an address that names nothing

#| The part after the # is no part of a report or of a digest.
sub not-a-part-of-a-report(Str $part, @parts --> Str) is export {
    "'#$part' is not a part of a report: {@parts.join(', ')}";
}

#| There was only a #part, or nothing at all.
constant NO-ADDRESS-GIVEN is export = 'no address given';

#| The address begins with another place's name.
sub not-an-address-here(Str $path --> Str) is export {
    "'$path' is not an address here: operations are local/operation/NAME";
}

#| A report was asked for a part only a digest has.
sub a-part-of-a-digest-not-of-a-report(Str $part, @parts --> Str) is export {
    "'#$part' is a part of a digest, not of a report: {@parts.join(', ')}";
}

#| The address is a report's id, and no report here has it.
sub no-report-has-the-id(Str $id --> Str) is export { "no report here has the id $id" }

#| What follows digest/ is not a number.
sub not-a-digest-number($word --> Str) is export { "'$word' is not a digest number" }

#| digest/N came with too much before it, or with no operation in use.
sub how-a-digest-is-named(Str $path --> Str) is export { "'$path': a digest is NAME/digest/N" }

#| The operation is here and has no digest of that number.
sub no-digest-at(Str $address --> Str) is export {
    "there is no digest $address here: 321 reports sweep makes one";
}

#| The part after the # is no part of a digest.
sub not-a-part-of-a-digest(Str $part, @parts --> Str) is export {
    "'#$part' is not a part of a digest: {@parts.join(', ')}";
}

#| A number alone was given, and no operation is in use to count from.
sub relative-and-no-operation-in-use(Str $path --> Str) is export {
    "'$path' is relative, and no operation is in use here: say which, as NAME/$path";
}

#| More numbers than a step and a report.
sub too-many-parts-for-a-relative-address(Str $path --> Str) is export {
    "'$path' has too many parts for a relative address";
}

#| More after the name than a step and a report.
sub too-many-parts-for-a-report(Str $path --> Str) is export {
    "'$path' has too many parts: a report is NAME/STEP/REPORT";
}

#| What follows the operation's name is not a number.
sub not-a-step-number($word --> Str) is export { "'$word' is not a step number" }

#| What follows the step's number is not a number.
sub not-a-report-number($word --> Str) is export { "'$word' is not a report number" }

#| The step is here and has no report of that number.
sub no-report-at(Str $address --> Str) is export { "there is no report $address here" }

# ------------------------------------------------------------ a look over the store

#| Each of these is one thing `check` found that is not as it was written.
constant AN-EARLIER-STORE-IS-STILL-HERE is export = 'an earlier 321 left .321/tracks here; it is no longer read';

#| A temporary file left among the reports, or the digests: a writer stopped part way.
sub a-write-was-left-half-done($file --> Str) is export { "a write was left half done: $file" }

#| A file numbered as a report that does not read as one.
sub not-a-report-file($file --> Str) is export { "not a report: $file" }

#| A report, or a digest, that says it is somewhere other than where it is kept.
sub the-file-says-it-is-elsewhere($file, $address --> Str) is export { "$file says it is $address" }

#| A report's dossier is gone, or its bytes no longer hash to the digest.
sub its-dossier-no-longer-matches(Str $address, $digest --> Str) is export {
    "$address: its dossier no longer matches $digest";
}

#| The same of its manifest.
sub its-manifest-no-longer-matches(Str $address, $digest --> Str) is export {
    "$address: its manifest no longer matches $digest";
}

#| A report links to a report that is no longer here.
sub its-link-points-at-a-report-not-here($address, $relation, $linked-address --> Str) is export {
    "$address: its $relation link points at a report that is not here ($linked-address)";
}

# ------------------------------------------------------------ a work reference and its link

#| What was given as a work reference is not a kind and an id.
sub not-a-work-reference(Str $given --> Str) is export {
    "'$given' is not a work reference: KIND:ID, as the work system names it";
}

#| Unlink, suspend or resume was asked of a reference with no link here.
sub the-reference-is-not-linked-here(Str $reference --> Str) is export { "$reference is not linked here" }

#| A link was to be put in a state that is none of the states there are.
sub what-a-link-may-be(@states --> Str) is export { "a link is {@states.join(' or ')}" }

#| Why a package joins no operation: its references lead to two of them.
sub linked-to-more-than-one-operation(@operations --> Str) is export {
    "its references are linked to more than one operation "
        ~ "({@operations.join(', ')}): it joins none";
}

#| Why a package joins no operation: the one it is linked to has gone.
sub linked-to-an-operation-no-longer-here($operation --> Str) is export {
    "it is linked to '$operation', which is no longer here";
}

# ------------------------------------------------------------ a link a trusted issuer makes itself

#| Why none is made: the package carries more than one reference of the
#| kind the issuer was trusted for.
sub too-many-references-to-choose-from(Int $references, Str $kind --> Str) is export {
    "it carries $references references of kind $kind: it joins none, rather than guess";
}

#| Why none is made: a person unlinked or suspended this reference.
sub only-a-person-links-it-again(Str $reference, $issuer, $state --> Str) is export {
    "$reference from $issuer is $state here; only a person links it again";
}

#| Why none is made: the name the new operation would take is in use.
sub the-name-it-would-take-is-in-use(Str $name --> Str) is export {
    "an operation called $name is here already, "
        ~ "and work is never put on an operation something else made";
}

#| The title of the operation made for an issuer's work.
sub work-from-the-issuer($issuer --> Str) is export { "work from $issuer" }

#| Why none is made: the new operation was refused, and its reason.
sub no-operation-could-be-made-for-it($why --> Str) is export {
    "an operation for it could not be made: $why";
}

#| How the link came about, as the link itself keeps it.
sub linked-by-a-trusted-issuer($issuer, $trusted-at --> Str) is export {
    "issuer $issuer, trusted by a person at $trusted-at";
}
