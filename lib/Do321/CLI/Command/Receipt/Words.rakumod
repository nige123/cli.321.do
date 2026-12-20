# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 receipt` says, in its own words: one receipt shown, one checked.
# The sentences live here, apart from the logic that chooses them, so they
# can be read and rewritten as writing: lib/Do321/CLI/Command/Receipt.rakumod
# finds the run or the file and decides which sentence is said, and when.
# (The rows of a receipt are the evidence's own, from Do321::Run::Evidence.)
# A sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.
unit module Do321::CLI::Command::Receipt::Words;

use Do321::Screen::Look;

# ---- receipt: a word it could not read

#| `321 receipt` with nothing after it.
constant SAY-WHAT-TO-DO-WITH-A-RECEIPT is export = 'say what to do';

#| A word after `321 receipt` that is neither show nor verify.
sub there-is-no-such-receipt-word($sub --> Str) is export { "there is no 'receipt $sub'" }

# ---- receipt show

#| `show` without exactly one run.
constant WHICH-RUN-TO-SHOW is export = 'which run? its id or the last three characters';

#| The next step when no run answers to what was typed.
constant WHERE-THE-RUNS-AND-THEIR-IDS-ARE is export = 'see your runs and their ids';

#| The title's last words for a run that has no receipt yet.
constant AND-IT-HAS-NOT-ENDED is export = ', not ended';

#| The next step under a receipt somebody has given an outcome.
constant THE-RECEIPT-AS-A-FILE is export = 'the receipt as a file';

#| The next step under a receipt nobody has said anything of yet.
constant SAY-WHAT-CAME-OF-IT is export = 'say what came of it';

# ---- receipt verify: a word it could not read

#| An option `verify` does not take: never read as the file.
sub verify-does-not-take($word --> Str) is export { "verify takes a receipt file and --key B64, not '$word'" }

#| `verify` with no file.
constant WHICH-FILE-TO-VERIFY is export = 'which file?';

# ---- receipt verify: it could not be checked

#| The file is not a receipt, and why: what the parser said, or the words below.
sub it-is-not-a-receipt($file, $why --> Str) is export {
    "321 receipt verify: {$file} is not a receipt: {$why}";
}

#| Why, where the file parsed and is no object.
constant NOT-A-JSON-OBJECT is export = 'not a JSON object';

#| The next step after it: where the receipts are.
constant THE-LAST-RUNS-ARE-LISTED-UNDER is export = 'the last runs are listed, each with its receipt, under';

#| No key was given and this home has none.
constant NO-KEY-TO-CHECK-AGAINST is export =
    "321 receipt verify: no key to check against: give --key <base64>, or make this 321's own";

#| The next step after it.
constant MAKE-A-KEY is export = 'make one';

#| The next step when the digest or the signature did not hold.
constant CHECK-IT-AGAINST-ITS-OWN-KEY is export = 'check it against the key it was signed with';

# ---- receipt verify: it held

#| The verdict, with the key the signature holds under.
sub the-receipt-is-verified($key-id --> Str) is export {
    "{glyph('yes')} verified: the digest matches the content and the signature holds under key $key-id";
}

#| Said last, so nobody reads a verified receipt as a verdict on the work.
constant IT-NEVER-SAYS-THE-WORK-IS-RIGHT is export =
    'That says the receipt is as it was issued; it never says the work is right.';
