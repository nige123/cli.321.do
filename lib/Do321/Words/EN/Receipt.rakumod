# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Receipt;

# What 321 says under the key 'receipt.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== receipt ====================

    # `321 receipt` with nothing after it.
    'receipt.say-what-to-do-with-a-receipt' =>
        'say what to do',

    # A word after `321 receipt` that is neither show nor verify.
    'receipt.there-is-no-such-receipt-word' =>
        'there is no \'receipt {sub}\'',

    # `show` without exactly one run.
    'receipt.which-run-to-show' =>
        'which run? its id or the last three characters',

    # The next step when no run answers to what was typed.
    'receipt.where-the-runs-and-their-ids-are' =>
        'see your runs and their ids',

    # The title's last words for a run that has no receipt yet.
    'receipt.and-it-has-not-ended' =>
        ', not ended',

    # The next step under a receipt somebody has given an outcome.
    'receipt.the-receipt-as-a-file' =>
        'the receipt as a file',

    # The next step under a receipt nobody has said anything of yet.
    'receipt.say-what-came-of-it' =>
        'say what came of it',

    # An option `verify` does not take: never read as the file.
    'receipt.verify-does-not-take' =>
        'verify takes a receipt file and --key B64, not \'{word}\'',

    # `verify` with no file.
    'receipt.which-file-to-verify' =>
        'which file?',

    # The file is not a receipt, and why: what the parser said, or the words below.
    'receipt.it-is-not-a-receipt' =>
        '321 receipt verify: {file} is not a receipt: {why}',

    # Why, where the file parsed and is no object.
    'receipt.not-a-json-object' =>
        'not a JSON object',

    # The next step after it: where the receipts are.
    'receipt.the-last-runs-are-listed-under' =>
        'the last runs are listed, each with its receipt, under',

    # No key was given and this home has none.
    'receipt.no-key-to-check-against' =>
        '321 receipt verify: no key to check against: give --key <base64>, or make this 321\'s own',

    # The next step after it.
    'receipt.make-a-key' =>
        'make one',

    # The next step when the digest or the signature did not hold.
    'receipt.check-it-against-its-own-key' =>
        'check it against the key it was signed with',

    # Said last, so nobody reads a verified receipt as a verdict on the work.
    'receipt.it-never-says-the-work-is-right' =>
        'That says the receipt is as it was issued; it never says the work is right.',

    # The verdict, with the key the signature holds under.
    'receipt.the-receipt-is-verified' =>
        '{mark} verified: the digest matches the content and the signature holds under key {key-id}',
;

#| The English catalogue of the part 'receipt': each key, and its words.
sub receipt-in-english(--> Hash) is export { %in-english }
