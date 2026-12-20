# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is wrong with a model connector, in the runtime's own words: the
# problems a connector document is checked for, and why a file in
# ~/.321/models/ was left out.  The sentences live here, apart from the
# logic that chooses them, so they can be read and rewritten as writing:
# lib/Do321/Harness/Models.rakumod decides which one is said, and when.  A
# sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.  The connectors built in are
# documents and stay with the module that reads them.
unit module Do321::Harness::Models::Words;

# ------------------------------------------------------------ the connector itself

#| The document does not name the schema this runtime reads.
sub schema-must-be(Str $schema --> Str) is export { "schema must be $schema" }

#| The provider is missing, or is not a short lower-case name.
constant PROVIDER-MUST-BE-A-LOWER-CASE-NAME is export = 'provider must be a lower-case name';

#| The access is neither of the two kinds.
constant ACCESS-MUST-BE-HARNESS-OR-RUNTIME is export = 'access must be harness or runtime';

#| The document does not say how the provider is signed in to.
constant AUTH-KIND-MUST-BE-STATED is export = 'auth.kind must be stated';

#| The document lists no models.
constant MODELS-MUST-LIST-ONE is export = 'models must list at least one model';

#| A secret was found under auth: a connector says where a credential is.
constant A-CONNECTOR-HOLDS-NO-CREDENTIAL is export =
    'a connector names where a credential is kept and never holds one';

# ------------------------------------------------------------ one model of its list

#| The entry at this place of the list is not an object.
sub a-model-must-be-an-object($place --> Str) is export { "models[$place] must be an object" }

#| Its size class is none of the classes there are.
sub its-tier-must-be-one-of($place, @tiers --> Str) is export {
    "models[$place].tier must be one of {@tiers.join(', ')}";
}

#| It has neither an id nor an alias to be asked for by.
sub a-model-needs-an-id-or-an-alias($place --> Str) is export { "models[$place] needs an id or an alias" }

#| One of its efforts is no effort setting.
sub is-not-an-effort-setting($place, $effort --> Str) is export {
    "models[$place].efforts: '$effort' is not an effort setting";
}

#| Its price is given and lacks one of the two rates.
sub its-price-needs-input-and-output($place --> Str) is export { "models[$place].price needs input and output" }

#| A secret was found on the model.
sub a-model-must-not-carry-a-key($place --> Str) is export { "models[$place] must not carry a key" }

# ------------------------------------------------------------ a file left out of the catalogue

#| A file in the models directory that is not a JSON object at all.
sub is-not-a-json-object(Str $file --> Str) is export { "$file: not a JSON object" }
