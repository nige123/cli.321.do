# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Trust::Issuers::Kept;

use Do321::JSON;
use Do321::Run::Dir;

#| The issuers a person trusts, as they are kept: issuers.json in this
#| 321's home, the owner's alone, written whole and atomically.  The keys
#| revoked here are kept apart from the issuers themselves: trusting an
#| issuer again, or forgetting it, never brings a revoked key back.

constant SCHEMA-ISSUERS is export = 'issuers.v1';
constant ISSUER-STATES  is export = <active suspended>;

#| Is this a time, as a key's life is written?
sub is-a-time(Str $written --> Bool) is export { so try DateTime.new($written) }

class IssuersKept is export {
    has IO::Path $.home;

    method file(--> IO::Path) { $!home.add('issuers.json') }

    #| What the file holds, or nothing where it is not there, does not
    #| read, or is of another schema.
    method !document(--> Hash) {
        return %() unless self.file.e;
        my $document = try parse-json(self.file.slurp);
        return %() unless $document ~~ Associative;
        return %() unless ($document<schema> // '') eq SCHEMA-ISSUERS;
        %$document;
    }

    method all(--> List) { @(self!document<issuers> // []).List }

    #| One issuer by name, or nothing when none of that name is trusted.
    method one(Str $name --> Hash) { self.all.first(*<name> eq $name) // %() }

    #| Every key revoked here for an issuer.
    method revoked-keys(Str $name --> List) {
        @(self!document<revoked> // []).grep(*<issuer> eq $name).List;
    }

    method has-revoked(Str $name, Str $key-id --> Bool) {
        so self.revoked-keys($name).first(*<keyId> eq $key-id);
    }

    #| Write the issuers as they now are.  What was revoked before stays,
    #| with anything newly revoked added to it.
    method save(@issuers, :@add-revoked) {
        $!home.mkdir unless $!home.d;
        my @revoked = |@(self!document<revoked> // []), |@add-revoked;
        my %document =
            schema  => SCHEMA-ISSUERS,
            issuers => @issuers.Array,
            revoked => @revoked.Array;
        write-atomic(self.file, encode-json-pretty(%document) ~ "\n");
        try self.file.chmod(0o600);
    }
}

# The same, asked by the home: what callers have always said.

sub issuers(IO::Path $home --> List) is export { IssuersKept.new(:$home).all }
sub issuer(IO::Path $home, Str $name --> Hash) is export { IssuersKept.new(:$home).one($name) }
sub revoked-keys(IO::Path $home, Str $name --> List) is export { IssuersKept.new(:$home).revoked-keys($name) }
