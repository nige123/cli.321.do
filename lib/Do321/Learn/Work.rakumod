# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Work;

#| One run as the sums need it.  Tokens and money are Int/Numeric when
#| the harness reported them and undefined when it did not: never zero.
class Work is export {
    has Str $.id;
    has Str $.agent = '';
    has Str $.harness = '';
    has Str $.status = '';
    has Str $.basis = '';
    has $.usd;
    has $.tokens;
    has Numeric $.seconds = 0;
    has Int $.attempts = 0;
    has Str $.place = '';         # the repository it worked in, '' when nothing here says
    has @.lessons;
    has Str $.outcome = '';       # accepted | rejected | corrected | '' for unknown
    has Str $.cause = '';         # what the outcome said went wrong, '' when it said nothing
    has Str $.version = '';       # the agent's, as its receipt gave it
    has Str $.digest = '';
    has Str $.ended = '';
    has Str $.receipt-digest = '';  # what the receipt's signature is over
    has Str $.signature = '';       # its value, '' for a receipt nobody signed
    has Str $.signed-by = '';       # the id of the key that signed it
    has DateTime $.started;
    has Str $.task = '';            # the kind of work, as the plan read it
    has Str $.profile = '';         # the configuration the run ended on
    has Str $.model = '';           # the model's name there, '' when the harness used its own
    has Str $.effort = '';
    has $.driven;                   # steers and answers a person gave it; undefined when nobody said
    method who(--> Str) { $!agent.contains('/') ?? $!agent.split('/').tail !! $!agent }
    method finished(--> Bool) { so $!status eq 'completed' | 'no_change' }
}
