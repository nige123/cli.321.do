# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Registry::Copy;

use Do321::JSON;
use Do321::JSON::Document;
use Do321::Run::Dir;
use Do321::Clock;
use Do321::Registry::Client;

#| The copy of the registry kept on this machine: the agents and skills
#| this person may see, and when they were last read.  321 works from the
#| copy when the registry cannot be reached.

class RegistryCopy is export {
    has IO::Path $.home;

    method !registry(--> RegistryClient) { RegistryClient.new(home => $!home) }
    method !file(Str $name --> IO::Path) { self!registry.dir.add($name) }
    method !keep(Str $name, $document) { write-atomic(self!file($name), encode-json($document) ~ "\n") }

    #| Fetch what this person may see and keep a copy.  A failure keeps the
    #| copy there was and records what went wrong; it never empties it.
    method sync(--> Hash) {
        my $registry = self!registry;
        private-dir($!home);
        private-dir($registry.dir);
        my %state =
            url       => $registry.url,
            triedAt   => now-to-the-second(),
            withToken => $registry.has-a-token;
        my $agents = try $registry.get('/api/agents');
        return self!keep-the-copy-there-was(%state, $!.message) if $!;
        self!keep('agents.json', $agents);
        %state<agents> = ($agents<agents> // []).elems;
        %state<tier> = ($agents<visibility> // 'public').Str;
        self!copy-the-skills(%state);
        %state<syncedAt> = now-to-the-second();
        self!keep('state.json', %state);
        %state;
    }

    #| The registry was not read: what was known stays, with what was
    #| tried and what went wrong said beside it.
    method !keep-the-copy-there-was(%tried, Str $what-went-wrong --> Hash) {
        my %state = |self.state, |%tried, error => $what-went-wrong;
        self!keep('state.json', %state);
        %state;
    }

    #| An older registry has agents and no skills: that is said, not failed.
    method !copy-the-skills(%state) {
        my $skills = try self!registry.get('/api/skills');
        if $! {
            %state<skillsNote> = $!.message;
            return;
        }
        self!keep('skills.json', $skills);
        %state<skills> = ($skills<skills> // []).elems;
    }

    #| When it was last read, as whom, and what came of it.
    method state(--> Hash) { (document-kept-at(self!file('state.json')) // {}).Hash }

    method agents(--> List) { self!listed('agents') }
    method skills(--> List) { self!listed('skills') }

    method !listed(Str $kind --> List) {
        my $copy = document-kept-at(self!file("$kind.json")) // {};
        @($copy{$kind} // []).grep(Associative).List;
    }
}

# The same, asked by the home: what callers have always said.

sub registry-sync(IO::Path $home --> Hash) is export { RegistryCopy.new(:$home).sync }
sub registry-state(IO::Path $home --> Hash) is export { RegistryCopy.new(:$home).state }
sub registry-agents(IO::Path $home --> List) is export { RegistryCopy.new(:$home).agents }
sub registry-skills(IO::Path $home --> List) is export { RegistryCopy.new(:$home).skills }
