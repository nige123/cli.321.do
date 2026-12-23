# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Registry::Client;

use Do321::JSON;
use Do321::JSON::Document;
use Do321::Run::Dir;
use Do321::Words;
use Do321::Registry::Refusal;

#| The registry as this 321 asks it: which one, as whom, and one question
#| at a time.  321 has no HTTP client of its own: it calls curl, by name,
#| and says so when curl is not there.

constant DEFAULT-REGISTRY is export = 'https://agents.321.do';

my sub without-closing-slash(Str $url --> Str) { $url.subst(/ '/' $ /, '') }

#| What curl is told for one question: where to ask, and as whom.  A
#| registry that is a directory of documents is never sent the token.
my sub curl-config-for(Str $url, Str $token) {
    my @config =
        "url = \"$url\"",
        'silent',
        'show-error',
        'max-time = 20',
        'header = "Accept: application/json"',
        'write-out = "\n%{http_code}"';
    @config.push("header = \"Authorization: Bearer $token\"") if $token ne '' and not $url.starts-with('file:');
    @config;
}

#| Run curl with its config on its standard input, so that neither the
#| token nor what is sent is ever on the command line.  Returns its exit
#| code, what it printed and what it complained of.
my sub ask-curl(@config --> List) {
    my $p = try run 'curl', '--config', '-', :in, :out, :err;
    refuse-because(phrase('registry.curl-is-needed-to-reach-the-registry')) without $p;
    $p.in.print(@config.join("\n") ~ "\n");
    try { $p.in.close; Nil };
    my $out = $p.out.slurp(:close);
    my $complaint = $p.err.slurp(:close).trim;
    ($p.exitcode, $out, $complaint);
}

#| Did the registry refuse what it was sent?  It says so with one of
#| these, and with "not found" for something sent to a place it has not.
my sub refused-what-was-sent(Str $code, Bool $sending --> Bool) {
    return True if $code eq '422' | '413' | '400' | '429';
    $code eq '404' && $sending;
}

#| Why it refused: in its own words where it gave any, else its code.
my sub why-it-refused(Str $code, Str $body --> Str) {
    my $said = try parse-json($body);
    my $message = $said ~~ Associative ?? ($said<message> // '') !! '';
    $message ne '' ?? ": $message" !! " ($code)";
}

#| The registry answered, and not with a yes: say what its answer means here.
my sub fail-unless-accepted(Str $code, Str $body, Str :$path, Str :$token, Bool :$sending) {
    refuse-because(phrase('registry.the-registry-refused-what-was-sent') ~ why-it-refused($code, $body))
        if refused-what-was-sent($code, $sending);
    refuse-because(phrase('registry.the-registry-wants-a-token')) if $code eq '401' and $token eq '';
    refuse-because(phrase('registry.the-registry-did-not-know-the-token')) if $code eq '401';
    refuse-because(phrase('registry.the-registry-has-nothing-you-may-see', :$path)) if $code eq '404';
    refuse-because(phrase('registry.the-registry-answered-with', :$code, :$path))
        unless $code eq '200' | '201' | '000';
}

class RegistryClient is export {
    has IO::Path $.home;

    #| Where what is kept of the registry lives on this machine.
    method dir(--> IO::Path) { $!home.add('registry') }
    method token-file(--> IO::Path) { $!home.add('registry-token') }
    method !settings-file(--> IO::Path) { $!home.add('registry.json') }

    #| The registry this 321 reads: DO_321_REGISTRY, else the one a person
    #| set, else agents.321.do.
    method url(--> Str) {
        return without-closing-slash(%*ENV<DO_321_REGISTRY>) if %*ENV<DO_321_REGISTRY>;
        my $settings = document-kept-at(self!settings-file) // {};
        without-closing-slash(($settings<url> // DEFAULT-REGISTRY).Str);
    }

    method set-url(Str $url) {
        private-dir($!home);
        write-atomic(self!settings-file, encode-json(%( url => without-closing-slash($url) )) ~ "\n");
    }

    #| Is it a directory of documents on this machine?  Such a registry
    #| can be read and not written to.
    method is-a-directory(--> Bool) { self.url.starts-with('file:') }

    #| The token this person was given, or '': DO_321_REGISTRY_TOKEN, else
    #| the file only they can read.  It is never printed and never logged.
    method token(--> Str) {
        return %*ENV<DO_321_REGISTRY_TOKEN> if %*ENV<DO_321_REGISTRY_TOKEN>;
        my $file = self.token-file;
        $file.e ?? $file.slurp.trim !! '';
    }

    method has-a-token(--> Bool) { self.token ne '' }

    #| Keep the token, or forget it when it is given as ''.
    method set-token(Str $token) {
        private-dir($!home);
        my $file = self.token-file;
        if $token eq '' {
            $file.unlink if $file.e;
            return;
        }
        $file.spurt($token ~ "\n");
        $file.chmod(0o600);
    }

    #| One question.  Returns the document the registry answered with, or
    #| throws with what went wrong in words a person can act on.  The
    #| token goes in a header, read by curl from its config on standard
    #| input, never on the command line.
    method get(Str $path, Str :$send = '') {
        my $url = self.url ~ $path;
        my $token = self.token;
        my @config = curl-config-for($url, $token);
        my $body-file = self!file-holding($send);
        LEAVE { try { .unlink if .e } with $body-file }
        @config.push("data-binary = \"\@{$body-file.absolute}\"", 'header = "Content-Type: application/json"')
            with $body-file;
        my ($exit-code, $out, $complaint) = ask-curl(@config);
        my @lines = $out.split("\n");
        my $code = @lines ?? @lines.pop.trim !! '';
        my $body = @lines.join("\n");
        self!fail-as-unreached($exit-code, $complaint, :$path) if $exit-code != 0;
        fail-unless-accepted($code, $body, :$path, :$token, sending => $send ne '');
        my $document = try parse-json($body);
        refuse-because(phrase('registry.the-registrys-answer-was-not-json', :$path)) unless $document ~~ Associative;
        $document;
    }

    #| Something to send goes by a file only this person can read, named
    #| to curl in its config: never on the command line.  Nil when there
    #| is nothing to send.
    method !file-holding(Str $send) {
        return Nil if $send eq '';
        refuse-because(phrase('registry.a-directory-registry-is-not-written-to')) if self.is-a-directory;
        private-dir(self.dir);
        my $file = self.dir.add('sending.json');
        $file.spurt($send);
        $file.chmod(0o600);
        $file;
    }

    #| curl got no answer: say why, in words a person can act on.
    method !fail-as-unreached($exit-code, Str $complaint, Str :$path) {
        refuse-because(phrase('registry.curl-is-needed-to-reach-the-registry')) if $exit-code == 127;
        refuse-because(phrase('registry.no-such-document-at-the-registry', :$path))
            if self.is-a-directory and $exit-code == 37;
        my $curl-said = $complaint ne '' ?? " ({$complaint.subst(/^ 'curl: ' /, '')})" !! '';
        refuse-because(phrase('registry.the-registry-could-not-be-reached', url => self.url) ~ $curl-said);
    }
}

# The same, asked by the home: what callers have always said.

sub registry-dir(IO::Path $home --> IO::Path) is export { RegistryClient.new(:$home).dir }
sub registry-token-file(IO::Path $home --> IO::Path) is export { RegistryClient.new(:$home).token-file }

sub registry-url(IO::Path $home --> Str) is export { RegistryClient.new(:$home).url }
sub set-registry-url(IO::Path $home, Str $url) is export { RegistryClient.new(:$home).set-url($url) }

sub registry-token(IO::Path $home --> Str) is export { RegistryClient.new(:$home).token }
sub set-registry-token(IO::Path $home, Str $token) is export { RegistryClient.new(:$home).set-token($token) }

sub registry-get(IO::Path $home, Str $path, Str :$send = '') is export {
    RegistryClient.new(:$home).get($path, :$send);
}
