# Copyright Nige Ltd. Author: Nigel Hamilton.
# Why a directive to a run under way is rejected, in the run's own words.
# The sentences live here, apart from the logic that chooses them, so they
# can be read and rewritten as writing: lib/Do321/Run/Directives.rakumod
# decides which is said, and when.  A sentence with something in it is a
# sub named for the moment it is said; a sentence that never changes is a
# constant.
#
# Each is the reason on a rejected directive: on the receipt, and in the
# event the person who sent it sees ("could not apply: ...").
unit module Do321::Run::Directives::Words;

# ------------------------------------------------------------ a directive that is not for this run

#| What arrived is no directive: what is wrong with it follows.
sub it-is-no-directive(Str $problems --> Str) is export { 'invalid directive: ' ~ $problems }

#| The directive was written for another package.
sub it-names-another-package($named, $this-package --> Str) is export {
    "directive names package $named but this run is $this-package";
}

#| The directive was written for another run of the package.
sub it-names-another-run($named, $this-run --> Str) is export {
    "directive names run $named but this run is $this-run";
}

# ------------------------------------------------------------ one that changes nothing

#| A second stop, while the run is stopping on the first.
sub already-stopping-on($directive-id --> Str) is export { 'already stopping on ' ~ $directive-id }

#| A pause, to a run that is paused or about to be.
constant IT-IS-ALREADY-PAUSED is export = 'already paused';

#| A resume, to a run that is not paused.
constant IT-IS-NOT-PAUSED is export = 'not paused';

# ------------------------------------------------------------ one that came too late

#| A pause or a resume the harness had not taken up when its attempt ended.
constant THE-ATTEMPT-ENDED-FIRST is export = 'attempt ended before it could be applied';

#| A directive that waited for one before it in the order, which never came.
sub the-one-before-never-arrived(Int $missing, Int $seq --> Str) is export {
    "sequence $missing never arrived, so seq $seq was never applied";
}

#| An instruction or a pause still waiting when the run ended.
constant THE-RUN-ENDED-FIRST is export = 'the run ended before it could be applied';

#| A directive handed over after the run had ended.
constant IT-ARRIVED-AFTER-THE-RUN-ENDED is export = 'arrived after the run ended';

# ------------------------------------------------------------ why it stopped

#| The reason a stop is given on the receipt when its directive gave none.
constant A-STOP-THAT-GAVE-NO-REASON is export = 'stop directive';
